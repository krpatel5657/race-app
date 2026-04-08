import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import Anthropic from "npm:@anthropic-ai/sdk";
import { error_response, ok_response } from "../shared/types.ts";

const anthropic = new Anthropic({ apiKey: Deno.env.get("ANTHROPIC_API_KEY") });

/**
 * generate_recap — Produces a weekly training summary with optional AI-generated
 * motivational text. Called from a scheduled trigger or a push notification handler.
 */
Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { headers: { "Access-Control-Allow-Origin": "*" } });
  }

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
  );

  let body: { user_id: string; use_ai?: boolean };
  try {
    body = await req.json();
  } catch {
    return error_response("Invalid JSON body");
  }

  const { user_id, use_ai = false } = body;
  if (!user_id) return error_response("user_id is required");

  // Fetch last 7 days of completed runs
  const week_ago = new Date();
  week_ago.setDate(week_ago.getDate() - 7);

  const { data: runs, error: runs_err } = await supabase
    .from("completed_runs")
    .select("actual_distance_miles, actual_duration_seconds, avg_pace_secs_per_mile, started_at")
    .eq("user_id", user_id)
    .gte("started_at", week_ago.toISOString())
    .order("started_at", { ascending: true });

  if (runs_err) return error_response("Failed to fetch runs", 500);

  // Fetch scheduled workouts for the week
  const { data: planned, error: plan_err } = await supabase
    .from("workouts")
    .select("is_completed, workout_type")
    .eq("user_id", user_id)
    .gte("scheduled_date", week_ago.toISOString().split("T")[0])
    .neq("workout_type", "rest");

  const total_miles = (runs ?? []).reduce((s, r) => s + r.actual_distance_miles, 0);
  const total_runs = (runs ?? []).length;
  const avg_pace = total_runs > 0
    ? (runs ?? []).reduce((s, r) => s + r.avg_pace_secs_per_mile, 0) / total_runs
    : 0;
  const completion_rate = planned?.length
    ? (planned.filter((w) => w.is_completed).length / planned.length)
    : 0;

  const stats = {
    total_miles: Math.round(total_miles * 10) / 10,
    total_runs,
    avg_pace_secs: Math.round(avg_pace),
    completion_rate: Math.round(completion_rate * 100),
    longest_run_miles: (runs ?? []).reduce((max, r) => Math.max(max, r.actual_distance_miles), 0),
  };

  let motivational_text = default_recap_text(stats);

  if (use_ai) {
    try {
      const prompt = [
        `This week's training summary for a runner:`,
        `- Total miles: ${stats.total_miles}`,
        `- Runs completed: ${stats.total_runs}`,
        `- Completion rate: ${stats.completion_rate}%`,
        `- Longest run: ${stats.longest_run_miles} miles`,
        avg_pace > 0 ? `- Average pace: ${format_pace(stats.avg_pace_secs)} /mile` : "",
      ].filter(Boolean).join("\n");

      const msg = await anthropic.messages.create({
        model: "claude-sonnet-4-6",
        max_tokens: 150,
        system:
          "You are an encouraging running coach writing a brief weekly recap. Write 2-3 motivational sentences that acknowledge the runner's effort this week and set a positive tone for next week. Be specific about their stats. Keep it under 60 words.",
        messages: [{ role: "user", content: prompt }],
      });
      motivational_text = (msg.content[0] as { text: string }).text.trim();
    } catch {
      // Fallback to deterministic text if AI is unavailable
    }
  }

  return ok_response({ stats, motivational_text });
});

function default_recap_text(stats: {
  total_miles: number; total_runs: number; completion_rate: number;
}): string {
  if (stats.total_runs === 0) {
    return "Rest week noted. Sometimes recovery is the most important training you can do. Get ready for next week!";
  }
  if (stats.completion_rate >= 90) {
    return `Excellent week — ${stats.total_miles} miles and a ${stats.completion_rate}% completion rate. You're building real consistency.`;
  }
  if (stats.completion_rate >= 60) {
    return `Solid effort this week with ${stats.total_miles} miles logged. Every run is a step forward.`;
  }
  return `You got ${stats.total_runs} run${stats.total_runs === 1 ? "" : "s"} in this week. Progress is progress — keep building.`;
}

function format_pace(secs: number): string {
  return `${Math.floor(secs / 60)}:${String(secs % 60).padStart(2, "0")}`;
}
