/**
 * VDOT calculation utilities based on Jack Daniels' Running Formula.
 * Used by evaluate_feasibility and generate_training_plan edge functions.
 *
 * VDOT is a pseudo-VO2max value that predicts race performance across distances.
 * Reference: Daniels' Running Formula, 3rd Edition.
 */

/** Known race distances in meters. */
export const RACE_DISTANCES: Record<string, number> = {
  "5k":            5000,
  "10k":           10000,
  "half_marathon": 21097,
  "marathon":      42195,
};

/**
 * Estimates VDOT from a recent race result.
 * Uses Daniels' percent VO2max curve for common race distances.
 */
export function estimate_vdot(race_type: string, time_seconds: number): number {
  const distance_m = RACE_DISTANCES[race_type];
  if (!distance_m) throw new Error(`Unknown race type: ${race_type}`);

  // velocity in m/min
  const velocity = (distance_m / time_seconds) * 60;

  // Daniels' oxygen cost formula: O2_cost = -4.60 + 0.182258 * v + 0.000104 * v^2
  const o2_cost = -4.60 + 0.182258 * velocity + 0.000104 * velocity * velocity;

  // Percent VO2max for the given race duration (Daniels table approximation)
  const pct_vo2max = pct_vo2max_for_duration(time_seconds);

  const vdot = o2_cost / pct_vo2max;
  return Math.round(vdot * 10) / 10;
}

/**
 * Predicts finish time in seconds for a target race given a VDOT value.
 */
export function predict_finish_time(race_type: string, vdot: number): number {
  const distance_m = RACE_DISTANCES[race_type];
  if (!distance_m) throw new Error(`Unknown race type: ${race_type}`);

  // Binary search over possible times to find the one that matches VDOT
  let lo = 60, hi = 36000; // 1 min to 10 hours
  for (let i = 0; i < 40; i++) {
    const mid = (lo + hi) / 2;
    const v = estimate_vdot(race_type, mid);
    if (v > vdot) lo = mid;
    else hi = mid;
  }
  return Math.round((lo + hi) / 2);
}

/**
 * Returns the fraction of VO2max sustainable for a given race duration.
 * Based on Daniels' table (Table 3.1 approximation).
 */
function pct_vo2max_for_duration(seconds: number): number {
  const minutes = seconds / 60;
  if (minutes <= 3.4)   return 1.00;
  if (minutes <= 4.5)   return 0.97;
  if (minutes <= 6)     return 0.94;
  if (minutes <= 8)     return 0.92;
  if (minutes <= 10)    return 0.90;
  if (minutes <= 13)    return 0.87;
  if (minutes <= 16)    return 0.86;
  if (minutes <= 20)    return 0.85;
  if (minutes <= 25)    return 0.84;
  if (minutes <= 30)    return 0.83;
  if (minutes <= 35)    return 0.82;
  if (minutes <= 40)    return 0.81;
  if (minutes <= 50)    return 0.80;
  if (minutes <= 60)    return 0.79;
  if (minutes <= 75)    return 0.78;
  if (minutes <= 90)    return 0.77;
  if (minutes <= 110)   return 0.76;
  if (minutes <= 130)   return 0.75;
  if (minutes <= 160)   return 0.74;
  if (minutes <= 190)   return 0.73;
  if (minutes <= 220)   return 0.72;
  return 0.71; // >220 min (4+ hour marathon range)
}

/**
 * Computes easy pace range in seconds/mile from VDOT.
 * Returns [min_pace, max_pace] where min is faster (lower number).
 */
export function easy_pace_range(vdot: number): [number, number] {
  // Easy pace is roughly 65–79% of vVO2max velocity, translated to sec/mile.
  // Simplified linear approximation against known VDOT reference tables.
  const base = 2900 - vdot * 22;
  return [Math.round(base), Math.round(base + 90)];
}

/**
 * Computes marathon pace in seconds/mile from VDOT.
 */
export function marathon_pace(vdot: number): number {
  return Math.round(3240 - vdot * 24);
}

/**
 * Computes tempo pace (lactate threshold) in seconds/mile from VDOT.
 */
export function tempo_pace(vdot: number): number {
  return Math.round(2730 - vdot * 20);
}

/**
 * Computes interval pace (5K effort) in seconds/mile from VDOT.
 */
export function interval_pace(vdot: number): number {
  return Math.round(2580 - vdot * 19);
}
