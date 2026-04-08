import SwiftData
import Foundation

@Model
final class GoalModel {
    var id: String
    var user_id: String
    var race_type: String
    var goal_type: String
    var goal_date: Date
    var priority_level: String
    var feasibility_label: String?     // "green" | "yellow" | "red"
    var target_time_seconds: Int?
    var custom_distance_miles: Double?
    var is_active: Bool
    var created_at: Date
    var updated_at: Date

    @Relationship(deleteRule: .cascade)
    var plans: [TrainingPlanModel] = []

    init(
        user_id: String,
        race_type: String,
        goal_type: String,
        goal_date: Date,
        priority_level: String,
        target_time_seconds: Int? = nil,
        custom_distance_miles: Double? = nil
    ) {
        self.id = UUID().uuidString
        self.user_id = user_id
        self.race_type = race_type
        self.goal_type = goal_type
        self.goal_date = goal_date
        self.priority_level = priority_level
        self.target_time_seconds = target_time_seconds
        self.custom_distance_miles = custom_distance_miles
        self.is_active = true
        self.created_at = Date()
        self.updated_at = Date()
    }
}
