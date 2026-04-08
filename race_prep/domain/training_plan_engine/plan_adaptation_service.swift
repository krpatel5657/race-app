import Foundation
import SwiftData

protocol PlanAdaptationServiceProtocol {
    func detect_and_adapt(plan: TrainingPlanModel, context: ModelContext) async throws
}

final class PlanAdaptationService: PlanAdaptationServiceProtocol {

    private let supabase = SupabaseClientProvider.shared

    func detect_and_adapt(plan: TrainingPlanModel, context: ModelContext) async throws {
        let missed = find_missed_workouts(in: plan)
        guard !missed.isEmpty else { return }

        let request = AdaptPlanRequestDTO(
            plan_id: plan.id,
            user_id: plan.user_id,
            reason: "missed_workouts",
            missed_workout_ids: missed.map { $0.id },
            weeks_remaining: weeks_remaining(for: plan)
        )

        let updated_plan: TrainingPlanDTO = try await supabase.functions
            .invoke("adapt_plan", options: .init(body: request))

        // Apply refresh — preserves is_edited_by_user workouts
        let service = TrainingPlanService()
        try service.apply_refresh(new_plan: updated_plan, existing_plan: plan, context: context)
    }

    // MARK: - Missed workout detection

    private func find_missed_workouts(in plan: TrainingPlanModel) -> [WorkoutModel] {
        let yesterday = Calendar.current.startOfDay(for: Date()).addingTimeInterval(-1)
        return plan.weeks.flatMap { $0.workouts }.filter { workout in
            workout.scheduled_date < yesterday &&
            !workout.is_completed &&
            workout.workout_type != "rest" &&
            !workout.is_edited_by_user
        }
    }

    private func weeks_remaining(for plan: TrainingPlanModel) -> Int {
        // Estimate based on total weeks vs weeks with all workouts completed
        plan.weeks_total - plan.weeks.filter { week in
            week.workouts.allSatisfy { $0.is_completed || $0.workout_type == "rest" }
        }.count
    }
}

// MARK: - Mock

final class MockPlanAdaptationService: PlanAdaptationServiceProtocol {
    var adapt_was_called = false
    var error_to_throw: Error? = nil

    func detect_and_adapt(plan: TrainingPlanModel, context: ModelContext) async throws {
        adapt_was_called = true
        if let error = error_to_throw { throw error }
    }
}
