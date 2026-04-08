/** Shared TypeScript types for all Race Prep edge functions. */

export interface runner_profile_snapshot {
  experience_level: "beginner" | "intermediate" | "advanced";
  weekly_mileage: number;
  training_frequency: number;
  available_days: string[];
  recent_race_results?: race_result[];
}

export interface race_result {
  race_type: string;
  time_seconds: number;
}

export interface goal_snapshot {
  race_type: string;
  goal_type: string;
  target_time_seconds: number | null;
  goal_date: string; // ISO 8601
  priority_level: "conservative" | "balanced" | "aggressive";
  custom_distance_miles?: number;
}

export interface plan_preferences_snapshot {
  intensity: "conservative" | "moderate" | "aggressive";
  mileage_priority: "mileage" | "speed" | "consistency" | "enjoyment";
  auto_adjust_on_miss: boolean;
  preferred_weekdays: string[];
}

export interface coaching_preferences_dto {
  alert_too_fast: boolean;
  alert_too_slow: boolean;
  alert_splits: boolean;
  alert_intervals: boolean;
  alert_distance_markers: boolean;
  alert_hr_zones: boolean;
  cue_type: "voice" | "haptic" | "visual" | "all";
  coaching_style: "minimal" | "supportive" | "performance" | "custom";
  cue_frequency_seconds: number;
}

export interface preference_patch {
  alert_too_fast?: boolean;
  alert_too_slow?: boolean;
  alert_splits?: boolean;
  alert_intervals?: boolean;
  alert_distance_markers?: boolean;
  alert_hr_zones?: boolean;
  cue_type?: "voice" | "haptic" | "visual" | "all";
  coaching_style?: "minimal" | "supportive" | "performance";
  cue_frequency_seconds?: number;
}

export interface feasibility_response {
  feasibility_label: "green" | "yellow" | "red";
  explanation_text: string;
  weeks_available: number;
  weeks_recommended_minimum: number;
  vdot_estimate: number | null;
  predicted_finish_seconds: number | null;
  gap_seconds: number | null;
  risk_factors: string[];
  suggested_alternatives: alternative_goal[];
}

export interface alternative_goal {
  race_type: string;
  target_time_seconds: number;
  goal_date: string;
  label: string;
}

export interface workout_dto {
  day_of_week: number;
  workout_type: string;
  planned_distance_miles: number | null;
  planned_duration_seconds: number | null;
  planned_pace_min_secs: number | null;
  planned_pace_max_secs: number | null;
  instructions: string;
  purpose: string;
}

export interface training_week_dto {
  week_number: number;
  focus: "base" | "build" | "peak" | "taper" | "cutback";
  planned_mileage: number;
  workouts: workout_dto[];
}

export interface training_plan_dto {
  weeks_total: number;
  weeks: training_week_dto[];
}

/** Utility: create a JSON error response. */
export function error_response(message: string, status = 400): Response {
  return new Response(JSON.stringify({ error: message }), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

/** Utility: create a JSON success response. */
export function ok_response(data: unknown): Response {
  return new Response(JSON.stringify(data), {
    status: 200,
    headers: { "Content-Type": "application/json" },
  });
}
