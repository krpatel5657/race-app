import Foundation

// MARK: - Training plan request / response DTOs

struct GeneratePlanRequestDTO: Codable {
    let goal_id: String
    let runner_profile: RunnerProfileSnapshotDTO
    let goal: GoalSnapshotDTO
    let plan_preferences: PlanPreferencesSnapshotDTO
}

struct PlanPreferencesSnapshotDTO: Codable {
    let intensity: String
    let mileage_priority: String
    let auto_adjust_on_miss: Bool
    let preferred_weekdays: [String]
}

struct GeneratePlanResponseDTO: Codable {
    let plan: TrainingPlanDTO
}

struct TrainingPlanDTO: Codable {
    let weeks_total: Int
    let weeks: [TrainingWeekDTO]
}

struct TrainingWeekDTO: Codable {
    let week_number: Int
    let focus: String
    let planned_mileage: Double
    let workouts: [WorkoutDTO]
}

struct WorkoutDTO: Codable {
    let day_of_week: Int
    let workout_type: String
    let planned_distance_miles: Double?
    let planned_duration_seconds: Int?
    let planned_pace_min_secs: Int?
    let planned_pace_max_secs: Int?
    let instructions: String
    let purpose: String
}

// MARK: - Plan adaptation DTOs

struct AdaptPlanRequestDTO: Codable {
    let plan_id: String
    let user_id: String
    let reason: String
    let missed_workout_ids: [String]?
    let new_available_days: [String]?
}

struct AdaptPlanResponseDTO: Codable {
    let adapted: Int
    let failed: Int
    let reason: String
}
