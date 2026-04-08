import SwiftData
import Foundation

@Model
final class RunnerProfileModel {
    var user_id: String
    var age_range: String
    var gender: String?
    var experience_level: String       // "beginner" | "intermediate" | "advanced"
    var weekly_mileage: Double
    var training_frequency: Int
    var injury_history: String?
    var available_days: [String]
    var coaching_style: String         // "minimal" | "supportive" | "performance" | "custom"
    var onboarding_completed: Bool
    var healthkit_authorized: Bool
    var created_at: Date
    var updated_at: Date

    @Relationship(deleteRule: .cascade)
    var goals: [GoalModel] = []

    init(
        user_id: String,
        age_range: String,
        experience_level: String,
        weekly_mileage: Double,
        training_frequency: Int,
        available_days: [String],
        coaching_style: String = "supportive",
        gender: String? = nil,
        injury_history: String? = nil
    ) {
        self.user_id = user_id
        self.age_range = age_range
        self.gender = gender
        self.experience_level = experience_level
        self.weekly_mileage = weekly_mileage
        self.training_frequency = training_frequency
        self.injury_history = injury_history
        self.available_days = available_days
        self.coaching_style = coaching_style
        self.onboarding_completed = false
        self.healthkit_authorized = false
        self.created_at = Date()
        self.updated_at = Date()
    }
}
