import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import {
  easy_pace_range,
  tempo_pace,
  interval_pace,
  marathon_pace,
  estimate_vdot,
} from "../shared/vdot.ts";
import {
  runner_profile_snapshot,
  goal_snapshot,
  plan_preferences_snapshot,
  training_plan_dto,
  training_week_dto,
  workout_dto,
  error_response,
  ok_response,
} from "../shared/types.ts";

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { headers: { "Access-Control-Allow-Origin": "*" } });
  }

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
  );

  let body: {
    goal_id: string;
    runner_profile: runner_profile_snapshot;
    goal: goal_snapshot;
    plan_preferences: plan_preferences_snapshot;
  };

  try {
    body = await req.json();
  } catch {
    return error_response("Invalid JSON body");
  }

  const { goal_id, runner_profile, goal, plan_preferences } = body;
  if (!goal_id || !runner_profile || !goal) {
    return error_response("Missing required fields");
  }

  // ── Derive VDOT and paces ─────────────────────────────────────────────────
  let vdot = 40; // default for no race data
  const best = (runner_profile.recent_race_results ?? [])
    .filter((r) => ["5k", "10k", "half_marathon", "marathon"].includes(r.race_type))[0];
  if (best) {
    try { vdot = estimate_vdot(best.race_type, best.time_seconds); } catch { /* use default */ }
  }

  const [easy_min, easy_max] = easy_pace_range(vdot);
  const t_pace = tempo_pace(vdot);
  const i_pace = interval_pace(vdot);
  const m_pace = marathon_pace(vdot);

  // ── Compute total weeks ───────────────────────────────────────────────────
  const today = new Date();
  const race_day = new Date(goal.goal_date);
  const total_weeks = Math.floor(
    (race_day.getTime() - today.getTime()) / (7 * 24 * 60 * 60 * 1000)
  );

  if (total_weeks < 4) return error_response("Goal date is too soon to generate a plan");

  // ── Build weeks ───────────────────────────────────────────────────────────
  const weeks: training_week_dto[] = [];
  const level = runner_profile.experience_level;
  const preferred = preferred_day_numbers(plan_preferences.preferred_weekdays);

  for (let w = 1; w <= total_weeks; w++) {
    const is_cutback = w % 4 === 0;
    const focus = compute_focus(w, total_weeks, goal.race_type);
    const target_mileage = compute_weekly_mileage(
      w, total_weeks, goal.race_type, runner_profile.weekly_mileage, is_cutback
    );

    const workouts = build_week_workouts(
      w, focus, level, target_mileage, preferred,
      { easy_min, easy_max, t_pace, i_pace, m_pace },
      goal.race_type, is_cutback
    );

    weeks.push({
      week_number: w,
      focus,
      planned_mileage: target_mileage,
      workouts,
    });
  }

  const plan: training_plan_dto = { weeks_total: total_weeks, weeks };

  // ── Persist to Supabase ───────────────────────────────────────────────────
  // Get user_id from goal
  const { data: goal_row, error: goal_err } = await supabase
    .from("goals")
    .select("user_id")
    .eq("id", goal_id)
    .single();

  if (goal_err || !goal_row) return error_response("Goal not found", 404);
  const user_id: string = goal_row.user_id;

  // Archive old active plans for this goal
  await supabase
    .from("training_plans")
    .update({ status: "archived" })
    .eq("goal_id", goal_id)
    .eq("status", "active");

  // Insert new plan
  const { data: plan_row, error: plan_err } = await supabase
    .from("training_plans")
    .insert({ goal_id, user_id, weeks_total: total_weeks, status: "active" })
    .select()
    .single();

  if (plan_err || !plan_row) return error_response("Failed to create plan", 500);

  // Insert weeks and workouts
  for (const week of plan.weeks) {
    const { data: week_row, error: week_err } = await supabase
      .from("training_weeks")
      .insert({
        plan_id: plan_row.id,
        user_id,
        week_number: week.week_number,
        focus: week.focus,
        planned_mileage: week.planned_mileage,
      })
      .select()
      .single();

    if (week_err || !week_row) continue;

    const week_start = new Date(today);
    week_start.setDate(today.getDate() + (week.week_number - 1) * 7);

    const workout_rows = week.workouts.map((wo) => {
      const scheduled = new Date(week_start);
      scheduled.setDate(week_start.getDate() + (wo.day_of_week - 1));
      return {
        week_id: week_row.id,
        user_id,
        day_of_week: wo.day_of_week,
        workout_type: wo.workout_type,
        scheduled_date: scheduled.toISOString().split("T")[0],
        planned_distance_miles: wo.planned_distance_miles,
        planned_duration_seconds: wo.planned_duration_seconds,
        planned_pace_min_secs: wo.planned_pace_min_secs,
        planned_pace_max_secs: wo.planned_pace_max_secs,
        instructions: wo.instructions,
        purpose: wo.purpose,
      };
    });

    await supabase.from("workouts").insert(workout_rows);
  }

  return ok_response({ plan });
});

// ── Plan generation helpers ───────────────────────────────────────────────────

function compute_focus(
  week: number, total: number, race_type: string
): training_week_dto["focus"] {
  if (week % 4 === 0) return "cutback";

  const pct = week / total;
  if (race_type === "marathon") {
    if (pct <= 0.44) return "base";
    if (pct <= 0.78) return "build";
    if (pct <= 0.89) return "peak";
    return "taper";
  }
  if (race_type === "half_marathon") {
    if (pct <= 0.43) return "base";
    if (pct <= 0.79) return "build";
    if (pct <= 0.93) return "peak";
    return "taper";
  }
  if (pct <= 0.40) return "base";
  if (pct <= 0.80) return "build";
  if (pct <= 0.90) return "peak";
  return "taper";
}

function compute_weekly_mileage(
  week: number, total: number, race_type: string,
  current_mileage: number, is_cutback: boolean
): number {
  const caps: Record<string, number> = {
    "5k": 30, "10k": 40, "half_marathon": 50, "marathon": 60, "custom": 40,
  };
  const peak = Math.max(current_mileage * 1.8, caps[race_type] ?? 40);
  const taper_start = total - 2;
  let mileage: number;

  if (week >= taper_start) {
    mileage = peak * (week === total ? 0.40 : 0.65);
  } else {
    mileage = current_mileage + ((peak - current_mileage) * (week / taper_start));
  }
  if (is_cutback) mileage *= 0.80;
  return Math.round(mileage * 2) / 2; // round to nearest 0.5
}

function build_week_workouts(
  week: number, focus: string, level: string, mileage: number,
  preferred: number[], paces: { easy_min: number; easy_max: number; t_pace: number; i_pace: number; m_pace: number },
  race_type: string, is_cutback: boolean
): workout_dto[] {
  const workouts: workout_dto[] = [];
  const run_days = preferred.slice(0, level === "beginner" ? 3 : level === "intermediate" ? 4 : 5);
  const long_day = run_days[run_days.length - 1]; // last preferred day = long run

  for (let day = 1; day <= 7; day++) {
    if (!run_days.includes(day)) {
      workouts.push(rest_workout(day));
      continue;
    }

    if (day === long_day) {
      const long_miles = Math.min(
        long_run_distance(mileage, race_type),
        race_type === "marathon" ? 22 : race_type === "half_marathon" ? 15 : 10
      );
      workouts.push(long_run_workout(day, long_miles, paces.easy_min, paces.easy_max));
      continue;
    }

    // Decide workout type based on focus and no consecutive hard days
    const prev = workouts[workouts.length - 1];
    const prev_is_hard = prev && (prev.workout_type === "tempo" || prev.workout_type === "intervals");

    const can_do_hard = !prev_is_hard && !is_cutback && week >= 5;
    const include_tempo = can_do_hard && level !== "beginner" && focus !== "base";
    const include_intervals = can_do_hard && level === "advanced" && (focus === "build" || focus === "peak");

    if (include_intervals && Math.random() < 0.5) {
      workouts.push(interval_workout(day, paces.i_pace));
    } else if (include_tempo) {
      workouts.push(tempo_workout(day, paces.t_pace));
    } else {
      const miles = Math.round((mileage * 0.15) * 2) / 2;
      workouts.push(easy_run_workout(day, Math.max(2, miles), paces.easy_min, paces.easy_max));
    }
  }

  return workouts;
}

function long_run_distance(weekly_mileage: number, race_type: string): number {
  if (race_type === "marathon")      return Math.min(weekly_mileage * 0.35, 22);
  if (race_type === "half_marathon") return Math.min(weekly_mileage * 0.35, 15);
  if (race_type === "10k")           return Math.min(weekly_mileage * 0.35, 10);
  return Math.min(weekly_mileage * 0.35, 7); // 5k
}

function preferred_day_numbers(days: string[]): number[] {
  const map: Record<string, number> = {
    monday: 1, tuesday: 2, wednesday: 3, thursday: 4,
    friday: 5, saturday: 6, sunday: 7,
  };
  const nums = days.map((d) => map[d.toLowerCase()]).filter(Boolean);
  return nums.length > 0 ? nums : [1, 3, 6]; // default Mon/Wed/Sat
}

function rest_workout(day: number): workout_dto {
  return {
    day_of_week: day, workout_type: "rest",
    planned_distance_miles: null, planned_duration_seconds: null,
    planned_pace_min_secs: null, planned_pace_max_secs: null,
    instructions: "Rest day. Focus on recovery, hydration, and sleep.",
    purpose: "Allow your body to adapt to training stress.",
  };
}

function easy_run_workout(day: number, miles: number, pace_min: number, pace_max: number): workout_dto {
  return {
    day_of_week: day, workout_type: "easy",
    planned_distance_miles: miles, planned_duration_seconds: Math.round(miles * pace_max),
    planned_pace_min_secs: pace_min, planned_pace_max_secs: pace_max,
    instructions: `Run ${miles} miles at a comfortable, conversational pace. You should be able to speak in full sentences.`,
    purpose: "Build aerobic base and support recovery between harder workouts.",
  };
}

function long_run_workout(day: number, miles: number, pace_min: number, pace_max: number): workout_dto {
  return {
    day_of_week: day, workout_type: "long",
    planned_distance_miles: miles, planned_duration_seconds: Math.round(miles * pace_max),
    planned_pace_min_secs: pace_min, planned_pace_max_secs: pace_max + 30,
    instructions: `Run ${miles} miles at an easy, sustainable pace. Bring water/fuel for runs over 8 miles.`,
    purpose: "Build endurance and fat-burning capacity. The cornerstone of your training week.",
  };
}

function tempo_workout(day: number, t_pace: number): workout_dto {
  return {
    day_of_week: day, workout_type: "tempo",
    planned_distance_miles: 4, planned_duration_seconds: null,
    planned_pace_min_secs: t_pace - 10, planned_pace_max_secs: t_pace + 10,
    instructions: "Warm up 1 mile easy. Run 2 miles at tempo pace (comfortably hard — you can speak a few words but not full sentences). Cool down 1 mile easy.",
    purpose: "Raise your lactate threshold and improve race pace efficiency.",
  };
}

function interval_workout(day: number, i_pace: number): workout_dto {
  return {
    day_of_week: day, workout_type: "intervals",
    planned_distance_miles: 5, planned_duration_seconds: null,
    planned_pace_min_secs: i_pace - 10, planned_pace_max_secs: i_pace + 10,
    instructions: "Warm up 1 mile easy. Run 6 × 400m at interval pace with 90-second easy jog recoveries. Cool down 1 mile easy.",
    purpose: "Improve VO2max, running economy, and top-end speed.",
  };
}
