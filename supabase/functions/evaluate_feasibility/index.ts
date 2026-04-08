import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import Anthropic from "npm:@anthropic-ai/sdk";
import {
  estimate_vdot,
  predict_finish_time,
  RACE_DISTANCES,
} from "../shared/vdot.ts";
import {
  runner_profile_snapshot,
  goal_snapshot,
  feasibility_response,
  alternative_goal,
  error_response,
  ok_response,
} from "../shared/types.ts";

const anthropic = new Anthropic({ apiKey: Deno.env.get("ANTHROPIC_API_KEY") });

const MINIMUM_WEEKS: Record<string, number> = {
  "5k": 8,
  "10k": 10,
  "half_marathon": 14,
  "marathon": 18,
  "custom": 8,
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { headers: { "Access-Control-Allow-Origin": "*" } });
  }

  let body: { runner_profile: runner_profile_snapshot; goal: goal_snapshot };
  try {
    body = await req.json();
  } catch {
    return error_response("Invalid JSON body");
  }

  const { runner_profile, goal } = body;
  if (!runner_profile || !goal) {
    return error_response("Missing runner_profile or goal");
  }

  // ── Step 1: Weeks available ──────────────────────────────────────────────
  const today = new Date();
  const goal_date = new Date(goal.goal_date);
  const weeks_available = Math.floor(
    (goal_date.getTime() - today.getTime()) / (7 * 24 * 60 * 60 * 1000)
  );
  const weeks_minimum = MINIMUM_WEEKS[goal.race_type] ?? 8;

  // ── Step 2: VDOT estimate ────────────────────────────────────────────────
  let vdot_estimate: number | null = null;
  let predicted_finish_seconds: number | null = null;
  let gap_seconds: number | null = null;

  const best_result = (runner_profile.recent_race_results ?? [])
    .filter((r) => RACE_DISTANCES[r.race_type])
    .sort((a, b) => {
      // prefer closest distance to the goal race
      const da = Math.abs(RACE_DISTANCES[a.race_type] - (RACE_DISTANCES[goal.race_type] ?? 5000));
      const db = Math.abs(RACE_DISTANCES[b.race_type] - (RACE_DISTANCES[goal.race_type] ?? 5000));
      return da - db;
    })[0];

  if (best_result) {
    try {
      vdot_estimate = estimate_vdot(best_result.race_type, best_result.time_seconds);
      if (RACE_DISTANCES[goal.race_type]) {
        predicted_finish_seconds = predict_finish_time(goal.race_type, vdot_estimate);
      }
      if (goal.target_time_seconds && predicted_finish_seconds) {
        gap_seconds = goal.target_time_seconds - predicted_finish_seconds;
      }
    } catch {
      // VDOT computation not possible — use mileage-based heuristic only
    }
  }

  // ── Step 3: Determine feasibility label ─────────────────────────────────
  const risk_factors: string[] = [];
  let label: "green" | "yellow" | "red" = "green";

  if (weeks_available < weeks_minimum) {
    label = "red";
    risk_factors.push(
      `Only ${weeks_available} weeks until race day; ${weeks_minimum} weeks recommended for a ${goal.race_type}.`
    );
  }

  if (gap_seconds !== null) {
    const gap_pct = Math.abs(gap_seconds) / (goal.target_time_seconds ?? 1);
    if (gap_seconds < 0) {
      // target is faster than predicted
      if (gap_pct > 0.20) {
        label = "red";
        risk_factors.push(
          `Your target finish time is ${format_time(Math.abs(gap_seconds))} faster than your predicted time based on recent results.`
        );
      } else if (gap_pct > 0.05 && label !== "red") {
        label = "yellow";
        risk_factors.push("Your target pace is ambitious relative to your recent race results.");
      }
    }
  }

  // Mileage ramp check: does current mileage require >50% increase to support the plan?
  const target_weekly_mileage = required_peak_mileage(goal.race_type, goal.goal_date);
  if (
    runner_profile.weekly_mileage > 0 &&
    target_weekly_mileage / runner_profile.weekly_mileage > 1.5 &&
    label !== "red"
  ) {
    label = "yellow";
    risk_factors.push("Reaching peak training mileage will require a significant ramp-up.");
  }

  if (runner_profile.training_frequency < 3 && goal.race_type === "marathon") {
    risk_factors.push("Marathon training is difficult with fewer than 3 run days per week.");
    if (label === "green") label = "yellow";
  }

  // ── Step 4: Generate alternatives ───────────────────────────────────────
  const alternatives: alternative_goal[] = [];
  if (label === "red") {
    // Alternative 1: same race, longer timeline
    const safe_weeks = Math.max(weeks_minimum, weeks_available + 8);
    const safe_date = new Date();
    safe_date.setDate(safe_date.getDate() + safe_weeks * 7);
    alternatives.push({
      race_type: goal.race_type,
      target_time_seconds: goal.target_time_seconds ?? predicted_finish_seconds ?? 0,
      goal_date: safe_date.toISOString().split("T")[0],
      label: `Same ${goal.race_type} goal, but with ${safe_weeks} weeks to prepare`,
    });

    // Alternative 2: same date, more realistic target
    if (predicted_finish_seconds) {
      alternatives.push({
        race_type: goal.race_type,
        target_time_seconds: Math.round(predicted_finish_seconds * 1.05),
        goal_date: goal.goal_date,
        label: `More realistic finish time for your current fitness`,
      });
    }
  }

  // ── Step 5: Generate explanation via Claude Haiku ────────────────────────
  let explanation_text = "";
  try {
    const haiku_prompt = [
      `Race type: ${goal.race_type}`,
      `Feasibility: ${label}`,
      `Weeks available: ${weeks_available} (minimum recommended: ${weeks_minimum})`,
      vdot_estimate ? `Estimated VDOT: ${vdot_estimate}` : "",
      predicted_finish_seconds ? `Predicted finish: ${format_time(predicted_finish_seconds)}` : "",
      goal.target_time_seconds ? `Target finish: ${format_time(goal.target_time_seconds)}` : "",
      risk_factors.length ? `Risk factors: ${risk_factors.join("; ")}` : "",
    ].filter(Boolean).join("\n");

    const msg = await anthropic.messages.create({
      model: "claude-haiku-4-5",
      max_tokens: 200,
      system:
        "You are a supportive running coach. Given a feasibility assessment, write 2-3 honest but encouraging sentences in plain English. Use only the provided data. Return only the explanation string, no JSON.",
      messages: [{ role: "user", content: haiku_prompt }],
    });
    explanation_text = (msg.content[0] as { text: string }).text.trim();
  } catch {
    explanation_text = label === "green"
      ? "This looks like a realistic goal based on your current fitness and available training time."
      : label === "yellow"
      ? "This is an ambitious goal that will require consistent training to achieve."
      : "This goal may be difficult to achieve safely in the available timeframe.";
  }

  const response: feasibility_response = {
    feasibility_label: label,
    explanation_text,
    weeks_available,
    weeks_recommended_minimum: weeks_minimum,
    vdot_estimate,
    predicted_finish_seconds,
    gap_seconds,
    risk_factors,
    suggested_alternatives: alternatives,
  };

  return ok_response(response);
});

// ── Helpers ──────────────────────────────────────────────────────────────────

function format_time(seconds: number): string {
  const h = Math.floor(seconds / 3600);
  const m = Math.floor((seconds % 3600) / 60);
  const s = seconds % 60;
  if (h > 0) return `${h}:${String(m).padStart(2, "0")}:${String(s).padStart(2, "0")}`;
  return `${m}:${String(s).padStart(2, "0")}`;
}

function required_peak_mileage(race_type: string, _goal_date: string): number {
  switch (race_type) {
    case "5k":            return 25;
    case "10k":           return 35;
    case "half_marathon": return 45;
    case "marathon":      return 55;
    default:              return 30;
  }
}
