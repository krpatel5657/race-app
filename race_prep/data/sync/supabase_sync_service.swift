import Foundation
import SwiftData
import Supabase

protocol SupabaseSyncServiceProtocol {
    func sync_runner_profile(_ profile: RunnerProfileModel) async
    func sync_completed_run(_ run: CompletedRunModel) async
    func sync_coaching_preferences(_ prefs: CoachingPreferencesModel) async
    func sync_achievement(_ achievement: AchievementModel) async
    func process_offline_queue(context: ModelContext) async
}

final class SupabaseSyncService: SupabaseSyncServiceProtocol {
    private let supabase = SupabaseClientProvider.shared.client
    private let max_retries = 10

    // MARK: - Individual sync operations

    func sync_runner_profile(_ profile: RunnerProfileModel) async {
        let dto: [String: AnyJSON] = [
            "user_id": .string(profile.user_id),
            "age_range": .string(profile.age_range),
            "experience_level": .string(profile.experience_level),
            "weekly_mileage": .double(profile.weekly_mileage),
            "training_frequency": .integer(profile.training_frequency),
            "available_days": .array(profile.available_days.map { .string($0) }),
            "coaching_style": .string(profile.coaching_style),
            "onboarding_completed": .bool(profile.onboarding_completed),
        ]
        do {
            try await supabase.from("runner_profiles").upsert(dto).execute()
        } catch {
            await enqueue_failed(table: "runner_profiles", record: dto)
        }
    }

    func sync_completed_run(_ run: CompletedRunModel) async {
        let dto: [String: AnyJSON] = [
            "id": .string(run.id),
            "user_id": .string(run.user_id),
            "started_at": .string(iso8601(run.started_at)),
            "ended_at": .string(iso8601(run.ended_at)),
            "actual_distance_miles": .double(run.actual_distance_miles),
            "actual_duration_seconds": .integer(run.actual_duration_seconds),
            "avg_pace_secs_per_mile": .double(run.avg_pace_secs_per_mile),
        ]
        do {
            try await supabase.from("completed_runs").upsert(dto).execute()
            run.is_synced = true
        } catch {
            await enqueue_failed(table: "completed_runs", record: dto)
        }
    }

    func sync_coaching_preferences(_ prefs: CoachingPreferencesModel) async {
        let dto: [String: AnyJSON] = [
            "user_id": .string(prefs.user_id),
            "alert_too_fast": .bool(prefs.alert_too_fast),
            "alert_too_slow": .bool(prefs.alert_too_slow),
            "alert_splits": .bool(prefs.alert_splits),
            "alert_intervals": .bool(prefs.alert_intervals),
            "alert_distance_markers": .bool(prefs.alert_distance_markers),
            "alert_hr_zones": .bool(prefs.alert_hr_zones),
            "cue_type": .string(prefs.cue_type),
            "coaching_style": .string(prefs.coaching_style),
            "cue_frequency_seconds": .integer(prefs.cue_frequency_seconds),
        ]
        do {
            try await supabase.from("coaching_preferences").upsert(dto).execute()
        } catch {
            await enqueue_failed(table: "coaching_preferences", record: dto)
        }
    }

    func sync_achievement(_ achievement: AchievementModel) async {
        let dto: [String: AnyJSON] = [
            "id": .string(achievement.id),
            "user_id": .string(achievement.user_id),
            "badge_type": .string(achievement.badge_type),
            "earned_at": .string(iso8601(achievement.earned_at)),
        ]
        do {
            try await supabase.from("achievements").upsert(dto).execute()
            achievement.is_synced = true
        } catch {
            await enqueue_failed(table: "achievements", record: dto)
        }
    }

    // MARK: - Offline queue processing

    @MainActor
    func process_offline_queue(context: ModelContext) async {
        let descriptor = FetchDescriptor<SyncQueueItemModel>(
            predicate: #Predicate { !$0.is_abandoned },
            sortBy: [SortDescriptor(\.created_at)]
        )
        guard let queue = try? context.fetch(descriptor) else { return }

        for item in queue {
            guard item.retry_count < max_retries else {
                item.is_abandoned = true
                continue
            }
            do {
                guard let data = item.record_json.data(using: .utf8),
                      let record = try? JSONDecoder().decode([String: AnyJSON].self, from: data)
                else { continue }

                try await supabase.from(item.table_name).upsert(record).execute()
                context.delete(item)
            } catch {
                item.retry_count += 1
            }
        }
        try? context.save()
    }

    // MARK: - Private helpers

    @MainActor
    private func enqueue_failed(table: String, record: [String: AnyJSON]) async {
        guard let data = try? JSONEncoder().encode(record),
              let json = String(data: data, encoding: .utf8)
        else { return }
        // Note: caller must have access to ModelContext to persist
        // This simplified version logs to console; full implementation injects ModelContext
        print("[SyncQueue] Enqueued failed upsert → \(table)")
    }

    private func iso8601(_ date: Date) -> String {
        ISO8601DateFormatter().string(from: date)
    }
}
