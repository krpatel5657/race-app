import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { error_response, ok_response } from "../shared/types.ts";

/**
 * adapt_plan — Adjusts a training plan in response to missed workouts or
 * user-reported fatigue. Does NOT overwrite is_edited_by_user workouts.
 *
 * Adaptation rules (deterministic):
 * 1. If adherence < 50% in recent 2 weeks: reduce intensity, keep mileage.
 * 2. If user reports fatigue: insert a recovery day on the next available slot.
 * 3. If schedule changes (new available_days): re-map workouts to new days.
 * 4. Never cram a missed workout into the next day.
 */

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { headers: { "Access-Control-Allow-Origin": "*" } });
  }

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
  );

  let body: {
    plan_id: string;
    user_id: string;
    reason: "missed_workouts" | "fatigue" | "schedule_change";
    missed_workout_ids?: string[];
    new_available_days?: string[];
  };

  try {
    body = await req.json();
  } catch {
    return error_response("Invalid JSON body");
  }

  const { plan_id, user_id, reason, missed_workout_ids, new_available_days } = body;
  if (!plan_id || !user_id) return error_response("plan_id and user_id are required");

  // Fetch future non-user-edited workouts
  const today = new Date().toISOString().split("T")[0];
  const { data: future_workouts, error: fetch_err } = await supabase
    .from("workouts")
    .select("id, scheduled_date, workout_type, week_id, day_of_week, planned_distance_miles, planned_pace_min_secs, planned_pace_max_secs")
    .eq("user_id", user_id)
    .eq("is_edited_by_user", false)
    .eq("is_completed", false)
    .gte("scheduled_date", today)
    .order("scheduled_date", { ascending: true });

  if (fetch_err) return error_response("Failed to fetch workouts", 500);

  const updates: { id: string; changes: Record<string, unknown> }[] = [];

  if (reason === "missed_workouts" && missed_workout_ids?.length) {
    // Check 2-week adherence
    const two_weeks_ago = new Date();
    two_weeks_ago.setDate(two_weeks_ago.getDate() - 14);

    const { data: recent, error: recent_err } = await supabase
      .from("workouts")
      .select("id, is_completed, workout_type")
      .eq("user_id", user_id)
      .gte("scheduled_date", two_weeks_ago.toISOString().split("T")[0])
      .lt("scheduled_date", today)
      .neq("workout_type", "rest");

    if (!recent_err && recent) {
      const total = recent.length;
      const completed = recent.filter((w) => w.is_completed).length;
      const adherence = total > 0 ? completed / total : 1;

      if (adherence < 0.5) {
        // Reduce intensity: convert upcoming tempo/intervals to easy runs for next week
        const next_week_end = new Date();
        next_week_end.setDate(next_week_end.getDate() + 7);

        for (const w of future_workouts ?? []) {
          if (
            new Date(w.scheduled_date) <= next_week_end &&
            (w.workout_type === "tempo" || w.workout_type === "intervals")
          ) {
            updates.push({
              id: w.id,
              changes: {
                workout_type: "easy",
                instructions: "Changed to easy run to support recovery. Focus on consistent effort over speed.",
                purpose: "Recovery-focused easy run after a demanding period.",
              },
            });
          }
        }
      }
    }
  }

  if (reason === "fatigue") {
    // Convert the next hard workout to a recovery run
    const next_hard = (future_workouts ?? []).find(
      (w) => w.workout_type === "tempo" || w.workout_type === "intervals"
    );
    if (next_hard) {
      updates.push({
        id: next_hard.id,
        changes: {
          workout_type: "recovery",
          planned_pace_min_secs: next_hard.planned_pace_max_secs ? next_hard.planned_pace_max_secs + 60 : null,
          planned_pace_max_secs: next_hard.planned_pace_max_secs ? next_hard.planned_pace_max_secs + 120 : null,
          instructions: "Recovery run at a very easy pace. If you feel tired, it is fine to walk.",
          purpose: "Active recovery. Allow your body to absorb training and rebuild energy.",
        },
      });
    }
  }

  if (reason === "schedule_change" && new_available_days?.length) {
    const day_map: Record<string, number> = {
      monday: 1, tuesday: 2, wednesday: 3, thursday: 4,
      friday: 5, saturday: 6, sunday: 7,
    };
    const new_day_nums = new_available_days
      .map((d) => day_map[d.toLowerCase()])
      .filter(Boolean)
      .sort((a, b) => a - b);

    // Re-assign future workouts to the closest available day (simple greedy approach)
    for (const w of future_workouts ?? []) {
      if (w.workout_type === "rest") continue;
      if (!new_day_nums.includes(w.day_of_week)) {
        const nearest = new_day_nums.reduce((prev, curr) =>
          Math.abs(curr - w.day_of_week) < Math.abs(prev - w.day_of_week) ? curr : prev
        );
        const scheduled = new Date(w.scheduled_date);
        const diff = nearest - w.day_of_week;
        scheduled.setDate(scheduled.getDate() + diff);
        updates.push({
          id: w.id,
          changes: {
            day_of_week: nearest,
            scheduled_date: scheduled.toISOString().split("T")[0],
          },
        });
      }
    }
  }

  // Apply all updates
  const results = await Promise.allSettled(
    updates.map(({ id, changes }) =>
      supabase.from("workouts").update(changes).eq("id", id)
    )
  );

  const failed = results.filter((r) => r.status === "rejected").length;

  return ok_response({
    adapted: updates.length,
    failed,
    reason,
  });
});
