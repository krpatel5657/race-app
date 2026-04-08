import Foundation
import Supabase
import SwiftData

/// Subscribes to Supabase Realtime changes on the `training_plans` and `workouts` tables
/// so server-pushed plan updates are applied to SwiftData automatically.
@MainActor
final class RealtimePlanListener {

    private let supabase = SupabaseClientProvider.shared.client
    private var channel: RealtimeChannelV2?
    private var plan_service = TrainingPlanService()

    // Called once when the user's session is active
    func start(user_id: String, context: ModelContext) async {
        let ch = await supabase.channel("plan_updates_\(user_id)")

        await ch.on(
            "postgres_changes",
            filter: ChannelFilter(
                event: "*",
                schema: "public",
                table: "workouts",
                filter: "user_id=eq.\(user_id)"
            )
        ) { [weak self] message in
            guard let self else { return }
            Task { @MainActor in
                await self.handle_workout_change(message: message, context: context)
            }
        }

        await ch.subscribe()
        channel = ch
    }

    func stop() async {
        await channel?.unsubscribe()
        channel = nil
    }

    // MARK: - Change handling

    private func handle_workout_change(message: RealtimeMessageV2, context: ModelContext) async {
        guard let record = message.payload["record"] as? [String: Any],
              let workout_id = record["id"] as? String
        else { return }

        // Fetch the matching local workout
        let descriptor = FetchDescriptor<WorkoutModel>(
            predicate: #Predicate { $0.id == workout_id }
        )
        guard let local = try? context.fetch(descriptor).first else { return }

        // Never overwrite user edits — server wins only for non-edited fields
        guard !local.is_edited_by_user else { return }

        if let distance = record["planned_distance_miles"] as? Double {
            local.planned_distance_miles = distance
        }
        if let type = record["workout_type"] as? String {
            local.workout_type = type
        }
        if let instructions = record["instructions"] as? String {
            local.instructions = instructions
        }

        try? context.save()
    }
}
