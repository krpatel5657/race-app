import Foundation

/// Builds a CoachingPolicy from the user's stored CoachingPreferencesModel.
/// This is the single place where preference data is translated into policy decisions.
enum PolicyEvaluator {

    static func evaluate(preferences: CoachingPreferencesModel) -> CoachingPolicy {
        CoachingPolicy(
            alert_too_fast: preferences.alert_too_fast,
            alert_too_slow: preferences.alert_too_slow,
            alert_splits: preferences.alert_splits,
            alert_intervals: preferences.alert_intervals,
            alert_distance_markers: preferences.alert_distance_markers,
            alert_hr_zones: preferences.alert_hr_zones,
            cue_type: preferences.cue_type,
            coaching_style: preferences.coaching_style,
            minimum_cue_interval_seconds: preferences.minimum_cue_interval_seconds,
            pace_too_fast_threshold_secs: preferences.pace_too_fast_threshold_secs,
            pace_too_slow_threshold_secs: preferences.pace_too_slow_threshold_secs
        )
    }

    static var `default`: CoachingPolicy {
        .default
    }
}
