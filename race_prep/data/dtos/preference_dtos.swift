import Foundation

// MARK: - Coaching preferences DTOs

struct CoachingPreferencesDTO: Codable {
    var alert_too_fast: Bool
    var alert_too_slow: Bool
    var alert_splits: Bool
    var alert_intervals: Bool
    var alert_distance_markers: Bool
    var alert_hr_zones: Bool
    var cue_type: String
    var coaching_style: String
    var cue_frequency_seconds: Int
}

extension CoachingPreferencesDTO {
    init(from model: CoachingPreferencesModel) {
        self.alert_too_fast = model.alert_too_fast
        self.alert_too_slow = model.alert_too_slow
        self.alert_splits = model.alert_splits
        self.alert_intervals = model.alert_intervals
        self.alert_distance_markers = model.alert_distance_markers
        self.alert_hr_zones = model.alert_hr_zones
        self.cue_type = model.cue_type
        self.coaching_style = model.coaching_style
        self.cue_frequency_seconds = model.cue_frequency_seconds
    }
}

// MARK: - NLP preference patch DTOs

struct NLPParseRequestDTO: Codable {
    let user_input: String
    let current_preferences: CoachingPreferencesDTO
}

struct NLPParseResponseDTO: Codable {
    let patch: PreferencePatchDTO
}

/// A sparse patch — only fields that should change are present.
struct PreferencePatchDTO: Codable {
    var alert_too_fast: Bool?
    var alert_too_slow: Bool?
    var alert_splits: Bool?
    var alert_intervals: Bool?
    var alert_distance_markers: Bool?
    var alert_hr_zones: Bool?
    var cue_type: String?
    var coaching_style: String?
    var cue_frequency_seconds: Int?

    var is_empty: Bool {
        [alert_too_fast, alert_too_slow, alert_splits, alert_intervals,
         alert_distance_markers, alert_hr_zones].allSatisfy { $0 == nil } &&
        cue_type == nil && coaching_style == nil && cue_frequency_seconds == nil
    }

    /// Human-readable description of what will change, for the confirmation diff screen.
    func diff_description(against current: CoachingPreferencesDTO) -> [String] {
        var changes: [String] = []
        if let v = alert_too_fast, v != current.alert_too_fast {
            changes.append("Pace-too-fast alerts: \(current.alert_too_fast ? "On" : "Off") → \(v ? "On" : "Off")")
        }
        if let v = alert_too_slow, v != current.alert_too_slow {
            changes.append("Pace-too-slow alerts: \(current.alert_too_slow ? "On" : "Off") → \(v ? "On" : "Off")")
        }
        if let v = alert_splits, v != current.alert_splits {
            changes.append("Split alerts: \(current.alert_splits ? "On" : "Off") → \(v ? "On" : "Off")")
        }
        if let v = cue_type, v != current.cue_type {
            changes.append("Alert style: \(current.cue_type) → \(v)")
        }
        if let v = coaching_style, v != current.coaching_style {
            changes.append("Coaching style: \(current.coaching_style) → \(v)")
        }
        if let v = cue_frequency_seconds, v != current.cue_frequency_seconds {
            changes.append("Alert frequency: every \(current.cue_frequency_seconds)s → every \(v)s")
        }
        return changes
    }

    /// Applies the patch to a CoachingPreferencesModel (mutating in place).
    func apply(to model: CoachingPreferencesModel) {
        if let v = alert_too_fast        { model.alert_too_fast = v }
        if let v = alert_too_slow        { model.alert_too_slow = v }
        if let v = alert_splits          { model.alert_splits = v }
        if let v = alert_intervals       { model.alert_intervals = v }
        if let v = alert_distance_markers{ model.alert_distance_markers = v }
        if let v = alert_hr_zones        { model.alert_hr_zones = v }
        if let v = cue_type              { model.cue_type = v }
        if let v = coaching_style        { model.coaching_style = v }
        if let v = cue_frequency_seconds { model.cue_frequency_seconds = v }
        model.updated_at = Date()
    }
}

// MARK: - Weekly recap DTOs

struct RecapRequestDTO: Codable {
    let user_id: String
    let use_ai: Bool
}

struct RecapResponseDTO: Codable {
    let stats: WeeklyStatsDTO
    let motivational_text: String
}

struct WeeklyStatsDTO: Codable {
    let total_miles: Double
    let total_runs: Int
    let avg_pace_secs: Int
    let completion_rate: Int
    let longest_run_miles: Double
}
