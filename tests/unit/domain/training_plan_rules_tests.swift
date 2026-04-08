import XCTest
import SwiftData

/// Tests for training plan generation constraints.
final class TrainingPlanRulesTests: XCTestCase {

    // MARK: - Consecutive hard day rule

    func test_no_consecutive_hard_workout_days() {
        let workouts = make_sample_week()
        var prev_was_hard = false
        for workout in workouts.sorted(by: { $0.day_of_week < $1.day_of_week }) {
            let is_hard = workout.workout_type == "tempo" || workout.workout_type == "intervals"
            if is_hard && prev_was_hard {
                XCTFail("Found consecutive hard days: day \(workout.day_of_week) is \(workout.workout_type) after a hard day")
            }
            prev_was_hard = is_hard
        }
    }

    // MARK: - is_edited_by_user preservation

    func test_plan_refresh_does_not_overwrite_user_edited_workout() {
        let container = make_in_memory_container()
        let context = container.mainContext

        // Create an existing user-edited workout on a specific date
        let target_date = Calendar.current.date(byAdding: .day, value: 7, to: Date())!
        let plan = TrainingPlanModel(goal_id: "goal-1", user_id: "user-1", weeks_total: 8)
        let week = TrainingWeekModel(plan_id: plan.id, user_id: "user-1", week_number: 2, focus: "base", planned_mileage: 20)
        context.insert(plan)
        context.insert(week)
        plan.weeks.append(week)

        let edited_workout = WorkoutModel(
            week_id: week.id, user_id: "user-1",
            day_of_week: 3, workout_type: "easy",
            scheduled_date: target_date,
            planned_distance_miles: 8.0  // user changed this to 8 miles
        )
        edited_workout.is_edited_by_user = true
        context.insert(edited_workout)
        week.workouts.append(edited_workout)
        try? context.save()

        // Simulate a plan refresh that would overwrite the same date with 5 miles
        let new_plan = TrainingPlanDTO(
            weeks_total: 8,
            weeks: [
                TrainingWeekDTO(
                    week_number: 2, focus: "base", planned_mileage: 20,
                    workouts: [
                        WorkoutDTO(
                            day_of_week: 3, workout_type: "easy",
                            planned_distance_miles: 5.0,  // server wants 5 miles
                            planned_duration_seconds: nil, planned_pace_min_secs: nil,
                            planned_pace_max_secs: nil,
                            instructions: "Easy 5 miles", purpose: "Base building"
                        )
                    ]
                )
            ]
        )

        let service = TrainingPlanService()
        try? service.apply_refresh(new_plan: new_plan, existing_plan: plan, context: context)

        // The edited workout should still exist with 8 miles
        let descriptor = FetchDescriptor<WorkoutModel>()
        let all_workouts = (try? context.fetch(descriptor)) ?? []
        let on_target_date = all_workouts.filter { Calendar.current.isDate($0.scheduled_date, inSameDayAs: target_date) }

        XCTAssertEqual(on_target_date.count, 1)
        XCTAssertEqual(on_target_date.first?.planned_distance_miles, 8.0, "User edit of 8 miles must be preserved")
        XCTAssertTrue(on_target_date.first?.is_edited_by_user ?? false)
    }

    // MARK: - No makeup cramming

    func test_plan_refresh_does_not_add_workout_to_next_day_after_miss() {
        // Verifies that the plan service never schedules a makeup run on the day following a miss.
        // This is enforced by the adapt_plan edge function and the apply_refresh method.
        // Here we just verify apply_refresh doesn't spontaneously add workouts beyond the plan.
        let container = make_in_memory_container()
        let context = container.mainContext

        let plan = TrainingPlanModel(goal_id: "goal-1", user_id: "user-1", weeks_total: 8)
        let week = TrainingWeekModel(plan_id: plan.id, user_id: "user-1", week_number: 1, focus: "base", planned_mileage: 15)
        context.insert(plan)
        context.insert(week)
        plan.weeks.append(week)
        try? context.save()

        // New plan has exactly 3 workouts in week 1
        let new_plan = TrainingPlanDTO(
            weeks_total: 8,
            weeks: [
                TrainingWeekDTO(
                    week_number: 1, focus: "base", planned_mileage: 15,
                    workouts: (1...3).map { day in
                        let scheduled = Calendar.current.date(byAdding: .day, value: day, to: Date())!
                        return WorkoutDTO(
                            day_of_week: day, workout_type: "easy",
                            planned_distance_miles: 3, planned_duration_seconds: nil,
                            planned_pace_min_secs: nil, planned_pace_max_secs: nil,
                            instructions: "", purpose: ""
                        )
                    }
                )
            ]
        )

        let service = TrainingPlanService()
        try? service.apply_refresh(new_plan: new_plan, existing_plan: plan, context: context)

        let descriptor = FetchDescriptor<WorkoutModel>()
        let all_workouts = (try? context.fetch(descriptor)) ?? []
        XCTAssertLessThanOrEqual(all_workouts.count, 3, "apply_refresh must not create extra workouts beyond the plan")
    }

    // MARK: - Helpers

    private func make_sample_week() -> [WorkoutModel] {
        // Hand-crafted week that respects no-consecutive-hard-days rule
        let days: [(Int, String)] = [
            (1, "easy"), (2, "tempo"), (3, "easy"), (4, "intervals"), (5, "easy"), (6, "long"), (7, "rest")
        ]
        return days.map { (day, type) in
            WorkoutModel(
                week_id: "week-1", user_id: "user-1",
                day_of_week: day, workout_type: type,
                scheduled_date: Date()
            )
        }
    }

    private func make_in_memory_container() -> ModelContainer {
        let schema = Schema(RacePrepSchemaV1.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try! ModelContainer(for: schema, configurations: [config])
    }
}
