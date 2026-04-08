import Foundation

// MARK: - Feasibility request / response DTOs

struct FeasibilityRequestDTO: Codable {
    let runner_profile: RunnerProfileSnapshotDTO
    let goal: GoalSnapshotDTO
}

struct RunnerProfileSnapshotDTO: Codable {
    let experience_level: String
    let weekly_mileage: Double
    let training_frequency: Int
    let available_days: [String]
    let recent_race_results: [RaceResultDTO]?
}

struct RaceResultDTO: Codable {
    let race_type: String
    let time_seconds: Int
}

struct GoalSnapshotDTO: Codable {
    let race_type: String
    let goal_type: String
    let target_time_seconds: Int?
    let goal_date: String         // "YYYY-MM-DD"
    let priority_level: String
    let custom_distance_miles: Double?
}

struct FeasibilityResponseDTO: Codable {
    let feasibility_label: String
    let explanation_text: String
    let weeks_available: Int
    let weeks_recommended_minimum: Int
    let vdot_estimate: Double?
    let predicted_finish_seconds: Int?
    let gap_seconds: Int?
    let risk_factors: [String]
    let suggested_alternatives: [AlternativeGoalDTO]
}

struct AlternativeGoalDTO: Codable {
    let race_type: String
    let target_time_seconds: Int
    let goal_date: String
    let label: String
}
