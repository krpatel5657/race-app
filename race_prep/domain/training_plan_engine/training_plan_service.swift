import Foundation
import SwiftData

protocol TrainingPlanServiceProtocol {
    func generate(request: GeneratePlanRequestDTO) async throws -> TrainingPlanDTO
    func persist(plan: TrainingPlanDTO, goal_id: String, user_id: String, context: ModelContext) throws
    func apply_refresh(new_plan: TrainingPlanDTO, existing_plan: TrainingPlanModel, context: ModelContext) throws
}

final class TrainingPlanService: TrainingPlanServiceProtocol {
    private let supabase = SupabaseClientProvider.shared.client

    func generate(request: GeneratePlanRequestDTO) async throws -> TrainingPlanDTO {
        let body = try JSONEncoder().encode(request)
        let response = try await supabase.functions.invoke(
            "generate_training_plan",
            options: FunctionInvokeOptions(body: body)
        )
        let decoded = try JSONDecoder().decode(GeneratePlanResponseDTO.self, from: response.data)
        return decoded.plan
    }

    func persist(plan: TrainingPlanDTO, goal_id: String, user_id: String, context: ModelContext) throws {
        let plan_model = TrainingPlanModel(goal_id: goal_id, user_id: user_id, weeks_total: plan.weeks_total)
        context.insert(plan_model)

        let calendar = Calendar.current
        let week_start = calendar.startOfWeek(for: Date())

        for week_dto in plan.weeks {
            let week_model = TrainingWeekModel(
                plan_id: plan_model.id,
                user_id: user_id,
                week_number: week_dto.week_number,
                focus: week_dto.focus,
                planned_mileage: week_dto.planned_mileage
            )
            context.insert(week_model)
            plan_model.weeks.append(week_model)

            let week_offset = (week_dto.week_number - 1) * 7
            guard let week_date = calendar.date(byAdding: .day, value: week_offset, to: week_start) else { continue }

            for workout_dto in week_dto.workouts {
                let day_offset = workout_dto.day_of_week - 1
                guard let scheduled = calendar.date(byAdding: .day, value: day_offset, to: week_date) else { continue }

                let workout_model = WorkoutModel(
                    week_id: week_model.id,
                    user_id: user_id,
                    day_of_week: workout_dto.day_of_week,
                    workout_type: workout_dto.workout_type,
                    scheduled_date: scheduled,
                    planned_distance_miles: workout_dto.planned_distance_miles,
                    planned_duration_seconds: workout_dto.planned_duration_seconds,
                    planned_pace_min_secs: workout_dto.planned_pace_min_secs,
                    planned_pace_max_secs: workout_dto.planned_pace_max_secs,
                    instructions: workout_dto.instructions,
                    purpose: workout_dto.purpose
                )
                context.insert(workout_model)
                week_model.workouts.append(workout_model)
            }
        }
        try context.save()
    }

    /// Applies a refreshed plan while preserving user-edited workouts.
    func apply_refresh(new_plan: TrainingPlanDTO, existing_plan: TrainingPlanModel, context: ModelContext) throws {
        let today = Calendar.current.startOfDay(for: Date())

        for week_model in existing_plan.weeks {
            for workout in week_model.workouts {
                // Preserve completed workouts and user-edited future workouts
                guard !workout.is_completed,
                      !workout.is_edited_by_user,
                      workout.scheduled_date >= today else { continue }
                context.delete(workout)
            }
        }

        // Insert new future workouts from refreshed plan
        let calendar = Calendar.current
        let week_start = calendar.startOfWeek(for: Date())

        for week_dto in new_plan.weeks {
            guard let week_model = existing_plan.weeks.first(where: { $0.week_number == week_dto.week_number })
            else { continue }

            week_model.focus = week_dto.focus
            week_model.planned_mileage = week_dto.planned_mileage

            let week_offset = (week_dto.week_number - 1) * 7
            guard let week_date = calendar.date(byAdding: .day, value: week_offset, to: week_start) else { continue }

            for workout_dto in week_dto.workouts {
                let day_offset = workout_dto.day_of_week - 1
                guard let scheduled = calendar.date(byAdding: .day, value: day_offset, to: week_date),
                      scheduled >= today else { continue }

                // Skip if user-edited workout exists on this date
                let already_edited = week_model.workouts.contains(where: {
                    calendar.isDate($0.scheduled_date, inSameDayAs: scheduled) && $0.is_edited_by_user
                })
                if already_edited { continue }

                let new_workout = WorkoutModel(
                    week_id: week_model.id,
                    user_id: existing_plan.user_id,
                    day_of_week: workout_dto.day_of_week,
                    workout_type: workout_dto.workout_type,
                    scheduled_date: scheduled,
                    planned_distance_miles: workout_dto.planned_distance_miles,
                    planned_duration_seconds: workout_dto.planned_duration_seconds,
                    planned_pace_min_secs: workout_dto.planned_pace_min_secs,
                    planned_pace_max_secs: workout_dto.planned_pace_max_secs,
                    instructions: workout_dto.instructions,
                    purpose: workout_dto.purpose
                )
                context.insert(new_workout)
                week_model.workouts.append(new_workout)
            }
        }
        try context.save()
    }
}

// MARK: - Mock

final class MockTrainingPlanService: TrainingPlanServiceProtocol {
    var plan = TrainingPlanDTO(weeks_total: 8, weeks: [])

    func generate(request: GeneratePlanRequestDTO) async throws -> TrainingPlanDTO { plan }
    func persist(plan: TrainingPlanDTO, goal_id: String, user_id: String, context: ModelContext) throws {}
    func apply_refresh(new_plan: TrainingPlanDTO, existing_plan: TrainingPlanModel, context: ModelContext) throws {}
}

private extension Calendar {
    func startOfWeek(for date: Date) -> Date {
        let components = dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return self.date(from: components) ?? date
    }
}
