import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import Anthropic from "npm:@anthropic-ai/sdk";
import { coaching_preferences_dto, preference_patch, error_response, ok_response } from "../shared/types.ts";

const anthropic = new Anthropic({ apiKey: Deno.env.get("ANTHROPIC_API_KEY") });

const SYSTEM_PROMPT = `You are a running coach assistant that translates natural-language coaching preferences into structured settings.

Given the user's instruction and their current preferences, return ONLY a JSON object (a "preference_patch") containing the fields that should change. Do not include fields that should remain unchanged. Do not include any explanation text — return only the raw JSON object.

The preference_patch schema (all fields are optional):
{
  "alert_too_fast": boolean,
  "alert_too_slow": boolean,
  "alert_splits": boolean,
  "alert_intervals": boolean,
  "alert_distance_markers": boolean,
  "alert_hr_zones": boolean,
  "cue_type": "voice" | "haptic" | "visual" | "all",
  "coaching_style": "minimal" | "supportive" | "performance",
  "cue_frequency_seconds": number (minimum 10, maximum 300)
}

Examples:
- "only tell me when I am too slow" → {"alert_too_fast": false, "alert_too_slow": true}
- "stop all voice alerts, use vibration only" → {"cue_type": "haptic"}
- "give me less frequent updates" → {"cue_frequency_seconds": 60}
- "minimal coaching" → {"coaching_style": "minimal", "alert_too_fast": false, "alert_distance_markers": false}

If the instruction is ambiguous or cannot be mapped to this schema, return an empty object {}.`;

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { headers: { "Access-Control-Allow-Origin": "*" } });
  }

  let body: { user_input: string; current_preferences: coaching_preferences_dto };
  try {
    body = await req.json();
  } catch {
    return error_response("Invalid JSON body");
  }

  const { user_input, current_preferences } = body;
  if (!user_input?.trim()) return error_response("user_input is required");

  const user_message = [
    `Current preferences: ${JSON.stringify(current_preferences)}`,
    `User instruction: "${user_input}"`,
  ].join("\n");

  let raw_patch: preference_patch = {};

  try {
    const msg = await anthropic.messages.create({
      model: "claude-haiku-4-5",
      max_tokens: 256,
      system: SYSTEM_PROMPT,
      messages: [{ role: "user", content: user_message }],
    });

    const text = (msg.content[0] as { text: string }).text.trim();
    // Strip markdown code fences if present
    const cleaned = text.replace(/^```json?\s*/i, "").replace(/\s*```$/i, "").trim();
    raw_patch = JSON.parse(cleaned);
  } catch {
    return ok_response({ patch: {} });
  }

  // Validate and sanitize the patch — only allow known keys with correct types
  const validated_patch: preference_patch = {};

  const bool_keys = [
    "alert_too_fast", "alert_too_slow", "alert_splits",
    "alert_intervals", "alert_distance_markers", "alert_hr_zones",
  ] as const;

  for (const key of bool_keys) {
    if (typeof raw_patch[key] === "boolean") {
      validated_patch[key] = raw_patch[key];
    }
  }

  if (["voice", "haptic", "visual", "all"].includes(raw_patch.cue_type as string)) {
    validated_patch.cue_type = raw_patch.cue_type;
  }

  if (["minimal", "supportive", "performance"].includes(raw_patch.coaching_style as string)) {
    validated_patch.coaching_style = raw_patch.coaching_style;
  }

  if (
    typeof raw_patch.cue_frequency_seconds === "number" &&
    raw_patch.cue_frequency_seconds >= 10 &&
    raw_patch.cue_frequency_seconds <= 300
  ) {
    validated_patch.cue_frequency_seconds = raw_patch.cue_frequency_seconds;
  }

  return ok_response({ patch: validated_patch });
});
