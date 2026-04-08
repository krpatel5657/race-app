import SwiftData
import Foundation

@Model
final class TrainingPlanModel {
    var id: String
    var goal_id: String
    var user_id: String
    var generated_at: Date
    var weeks_total: Int
    var status: String      // "active" | "completed" | "archived"

    @Relationship(deleteRule: .cascade)
    var weeks: [TrainingWeekModel] = []

    init(goal_id: String, user_id: String, weeks_total: Int) {
        self.id = UUID().uuidString
        self.goal_id = goal_id
        self.user_id = user_id
        self.generated_at = Date()
        self.weeks_total = weeks_total
        self.status = "active"
    }
}

@Model
final class TrainingWeekModel {
    var id: String
    var plan_id: String
    var user_id: String
    var week_number: Int
    var focus: String       // "base" | "build" | "peak" | "taper" | "cutback"
    var planned_mileage: Double

    @Relationship(deleteRule: .cascade)
    var workouts: [WorkoutModel] = []

    init(plan_id: String, user_id: String, week_number: Int, focus: String, planned_mileage: Double) {
        self.id = UUID().uuidString
        self.plan_id = plan_id
        self.user_id = user_id
        self.week_number = week_number
        self.focus = focus
        self.planned_mileage = planned_mileage
    }
}

@Model
final class WorkoutModel {
    var id: String
    var week_id: String
    var user_id: String
    var day_of_week: Int              // 1=Monday … 7=Sunday
    var workout_type: String
    var scheduled_date: Date
    var planned_distance_miles: Double?
    var planned_duration_seconds: Int?
    var planned_pace_min_secs: Int?
    var planned_pace_max_secs: Int?
    var instructions: String
    var purpose: String
    var is_edited_by_user: Bool
    var is_completed: Bool
    var created_at: Date
    var updated_at: Date

    @Relationship(deleteRule: .nullify)
    var completed_run: CompletedRunModel?

    init(
        week_id: String,
        user_id: String,
        day_of_week: Int,
        workout_type: String,
        scheduled_date: Date,
        planned_distance_miles: Double? = nil,
        planned_duration_seconds: Int? = nil,
        planned_pace_min_secs: Int? = nil,
        planned_pace_max_secs: Int? = nil,
        instructions: String = "",
        purpose: String = ""
    ) {
        self.id = UUID().uuidString
        self.week_id = week_id
        self.user_id = user_id
        self.day_of_week = day_of_week
        self.workout_type = workout_type
        self.scheduled_date = scheduled_date
        self.planned_distance_miles = planned_distance_miles
        self.planned_duration_seconds = planned_duration_seconds
        self.planned_pace_min_secs = planned_pace_min_secs
        self.planned_pace_max_secs = planned_pace_max_secs
        self.instructions = instructions
        self.purpose = purpose
        self.is_edited_by_user = false
        self.is_completed = false
        self.created_at = Date()
        self.updated_at = Date()
    }
}
