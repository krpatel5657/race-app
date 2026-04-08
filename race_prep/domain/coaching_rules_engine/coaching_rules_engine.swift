import Foundation

// MARK: - Types

enum HeartRateZone: Int, CaseIterable {
    case zone1 = 1  // recovery:  <60% max HR
    case zone2 = 2  // aerobic:   60-70%
    case zone3 = 3  // tempo:     70-80%
    case zone4 = 4  // threshold: 80-90%
    case zone5 = 5  // VO2max:    >90%

    static func zone(for bpm: Double, max_hr: Double) -> HeartRateZone {
        let pct = bpm / max_hr
        switch pct {
        case ..<0.60: return .zone1
        case ..<0.70: return .zone2
        case ..<0.80: return .zone3
        case ..<0.90: return .zone4
        default:      return .zone5
        }
    }

    /// Tanaka formula: 208 - 0.7 * age
    static func max_hr(age: Double) -> Double { 208 - 0.7 * age }

    /// Estimate from age_range string midpoint
    static func max_hr_from_age_range(_ range: String) -> Double {
        let midpoints: [String: Double] = [
            "Under 18": 15, "18-24": 21, "25-34": 30,
            "35-44": 40, "45-54": 50, "55-64": 60, "65+": 70
        ]
        let age = midpoints[range] ?? 35
        return max_hr(age: age)
    }
}

struct RunUpdate {
    let current_pace_secs_per_mile: Double
    let target_pace_secs_per_mile: Double
    let pace_tolerance_secs: Double      // default ±15
    let distance_miles: Double
    let elapsed_seconds: TimeInterval
    let heart_rate_bpm: Double?
    let current_segment_index: Int?
    let heart_rate_zone: HeartRateZone?
    let previous_hr_zone: HeartRateZone?
    let previous_distance_miles: Double  // for split detection
}

enum CoachingCue: Equatable {
    case pace_too_fast(seconds_over: Double)
    case pace_too_slow(seconds_under: Double)
    case split_complete(split_number: Int, split_pace_secs: Double)
    case interval_transition(next_segment_index: Int)
    case distance_marker(miles: Double)
    case heart_rate_zone_change(zone: HeartRateZone)
    case safety_critical(message: String) // bypasses rate limiter

    var type_key: String {
        switch self {
        case .pace_too_fast:        return "pace_too_fast"
        case .pace_too_slow:        return "pace_too_slow"
        case .split_complete:       return "split_complete"
        case .interval_transition:  return "interval_transition"
        case .distance_marker:      return "distance_marker"
        case .heart_rate_zone_change: return "hr_zone_change"
        case .safety_critical:      return "safety_critical"
        }
    }

    var is_safety_critical: Bool {
        if case .safety_critical = self { return true }
        return false
    }
}

struct CoachingPolicy {
    let alert_too_fast: Bool
    let alert_too_slow: Bool
    let alert_splits: Bool
    let alert_intervals: Bool
    let alert_distance_markers: Bool
    let alert_hr_zones: Bool
    let cue_type: String
    let coaching_style: String
    let minimum_cue_interval_seconds: Int
    let pace_too_fast_threshold_secs: Double     // default 10
    let pace_too_slow_threshold_secs: Double     // default 15

    static let `default` = CoachingPolicy(
        alert_too_fast: true, alert_too_slow: true, alert_splits: true,
        alert_intervals: true, alert_distance_markers: false, alert_hr_zones: false,
        cue_type: "voice", coaching_style: "supportive",
        minimum_cue_interval_seconds: 30,
        pace_too_fast_threshold_secs: 10,
        pace_too_slow_threshold_secs: 15
    )
}

// MARK: - Engine

protocol CoachingRulesEngineProtocol {
    func evaluate(update: RunUpdate, policy: CoachingPolicy) -> [CoachingCue]
}

final class CoachingRulesEngine: CoachingRulesEngineProtocol {

    func evaluate(update: RunUpdate, policy: CoachingPolicy) -> [CoachingCue] {
        var cues: [CoachingCue] = []

        // Pace too fast
        if policy.alert_too_fast && update.target_pace_secs_per_mile > 0 {
            let diff = update.target_pace_secs_per_mile - update.current_pace_secs_per_mile
            if diff > policy.pace_too_fast_threshold_secs {
                cues.append(.pace_too_fast(seconds_over: diff))
            }
        }

        // Pace too slow
        if policy.alert_too_slow && update.target_pace_secs_per_mile > 0 {
            let diff = update.current_pace_secs_per_mile - update.target_pace_secs_per_mile
            if diff > policy.pace_too_slow_threshold_secs {
                cues.append(.pace_too_slow(seconds_under: diff))
            }
        }

        // Split complete
        if policy.alert_splits {
            let old_split = Int(update.previous_distance_miles)
            let new_split = Int(update.distance_miles)
            if new_split > old_split && update.distance_miles > 0 {
                cues.append(.split_complete(
                    split_number: new_split,
                    split_pace_secs: update.current_pace_secs_per_mile
                ))
            }
        }

        // HR zone change
        if policy.alert_hr_zones,
           let current_zone = update.heart_rate_zone,
           let prev_zone = update.previous_hr_zone,
           current_zone != prev_zone {
            cues.append(.heart_rate_zone_change(zone: current_zone))

            // Safety: HR in Zone 5 for non-interval workout
            if current_zone == .zone5 {
                cues.append(.safety_critical(message: "Heart rate very high. Consider slowing down."))
            }
        }

        // Distance markers (every 0.5 miles when enabled)
        if policy.alert_distance_markers {
            let old_half = Int(update.previous_distance_miles * 2)
            let new_half = Int(update.distance_miles * 2)
            if new_half > old_half && update.distance_miles > 0 {
                cues.append(.distance_marker(miles: Double(new_half) / 2.0))
            }
        }

        return cues
    }
}
