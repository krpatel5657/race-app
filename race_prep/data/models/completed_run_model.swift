import SwiftData
import Foundation

@Model
final class CompletedRunModel {
    var id: String
    var user_id: String
    var workout_id: String?             // nil for unplanned runs
    var started_at: Date
    var ended_at: Date
    var actual_distance_miles: Double
    var actual_duration_seconds: Int
    var avg_pace_secs_per_mile: Double
    var calories: Double?
    var route_polyline: String?         // Google Encoded Polyline format
    var splits_json: String?            // JSON array of split objects
    var healthkit_uuid: String?         // deduplication key
    var is_synced: Bool

    init(
        user_id: String,
        started_at: Date,
        ended_at: Date,
        actual_distance_miles: Double,
        actual_duration_seconds: Int,
        workout_id: String? = nil,
        calories: Double? = nil,
        route_polyline: String? = nil,
        splits_json: String? = nil,
        healthkit_uuid: String? = nil
    ) {
        self.id = UUID().uuidString
        self.user_id = user_id
        self.workout_id = workout_id
        self.started_at = started_at
        self.ended_at = ended_at
        self.actual_distance_miles = actual_distance_miles
        self.actual_duration_seconds = actual_duration_seconds
        self.avg_pace_secs_per_mile = actual_distance_miles > 0
            ? Double(actual_duration_seconds) / actual_distance_miles
            : 0
        self.calories = calories
        self.route_polyline = route_polyline
        self.splits_json = splits_json
        self.healthkit_uuid = healthkit_uuid
        self.is_synced = false
    }
}

@Model
final class CoachingPreferencesModel {
    var user_id: String
    var alert_too_fast: Bool
    var alert_too_slow: Bool
    var alert_splits: Bool
    var alert_intervals: Bool
    var alert_distance_markers: Bool
    var alert_hr_zones: Bool
    var cue_type: String              // "voice" | "haptic" | "visual" | "all"
    var coaching_style: String
    var cue_frequency_seconds: Int
    var custom_rules_json: String?
    var updated_at: Date

    init(user_id: String) {
        self.user_id = user_id
        self.alert_too_fast = true
        self.alert_too_slow = true
        self.alert_splits = true
        self.alert_intervals = true
        self.alert_distance_markers = false
        self.alert_hr_zones = false
        self.cue_type = "voice"
        self.coaching_style = "supportive"
        self.cue_frequency_seconds = 30
        self.updated_at = Date()
    }
}

@Model
final class PlanPreferencesModel {
    var user_id: String
    var intensity: String             // "conservative" | "moderate" | "aggressive"
    var mileage_priority: String      // "mileage" | "speed" | "consistency" | "enjoyment"
    var auto_adjust_on_miss: Bool
    var preferred_weekdays: [String]
    var updated_at: Date

    init(user_id: String) {
        self.user_id = user_id
        self.intensity = "moderate"
        self.mileage_priority = "consistency"
        self.auto_adjust_on_miss = true
        self.preferred_weekdays = ["monday", "wednesday", "saturday"]
        self.updated_at = Date()
    }
}

@Model
final class NotificationPreferencesModel {
    var user_id: String
    var pre_run_reminder_minutes: Int
    var post_run_prompt: Bool
    var weekly_recap_day: Int         // 1=Monday … 7=Sunday
    var achievement_alerts: Bool
    var updated_at: Date

    init(user_id: String) {
        self.user_id = user_id
        self.pre_run_reminder_minutes = 30
        self.post_run_prompt = true
        self.weekly_recap_day = 1
        self.achievement_alerts = true
        self.updated_at = Date()
    }
}

@Model
final class AchievementModel {
    var id: String
    var user_id: String
    var badge_type: String
    var earned_at: Date
    var metadata_json: String?
    var is_synced: Bool

    init(user_id: String, badge_type: String, metadata_json: String? = nil) {
        self.id = UUID().uuidString
        self.user_id = user_id
        self.badge_type = badge_type
        self.earned_at = Date()
        self.metadata_json = metadata_json
        self.is_synced = false
    }
}

@Model
final class SyncQueueItemModel {
    var id: String
    var operation_type: String        // "upsert" | "delete"
    var table_name: String
    var record_json: String
    var created_at: Date
    var retry_count: Int
    var is_abandoned: Bool

    init(operation_type: String, table_name: String, record_json: String) {
        self.id = UUID().uuidString
        self.operation_type = operation_type
        self.table_name = table_name
        self.record_json = record_json
        self.created_at = Date()
        self.retry_count = 0
        self.is_abandoned = false
    }
}
