import Foundation
import SwiftData

// MARK: - Badge definitions

enum BadgeID: String, CaseIterable {
    case first_run       = "first_run"
    case streak_3        = "streak_3"
    case streak_7        = "streak_7"
    case streak_30       = "streak_30"
    case distance_5k     = "distance_5k"
    case distance_10k    = "distance_10k"
    case distance_half   = "distance_half"
    case distance_full   = "distance_full"
    case total_50_miles  = "total_50_miles"
    case total_100_miles = "total_100_miles"

    var display_name: String {
        switch self {
        case .first_run:       return "First Steps"
        case .streak_3:        return "Hat Trick"
        case .streak_7:        return "Week Warrior"
        case .streak_30:       return "Iron Runner"
        case .distance_5k:     return "5K Finisher"
        case .distance_10k:    return "10K Finisher"
        case .distance_half:   return "Half Marathoner"
        case .distance_full:   return "Marathoner"
        case .total_50_miles:  return "50 Mile Club"
        case .total_100_miles: return "Century Club"
        }
    }
}

// MARK: - Engine

protocol AchievementEngineProtocol {
    /// Evaluates whether any new badges should be awarded after `run` is completed.
    /// Idempotent — won't double-award an already-earned badge.
    /// Returns the list of newly awarded achievements (empty if none).
    @discardableResult
    func evaluate(after run: CompletedRunModel, context: ModelContext) -> [AchievementModel]
}

final class AchievementEngine: AchievementEngineProtocol {

    @discardableResult
    func evaluate(after run: CompletedRunModel, context: ModelContext) -> [AchievementModel] {
        let existing_ids = fetch_earned_badge_ids(context: context)
        let all_runs = fetch_all_runs(context: context)
        let streak = compute_streak(runs: all_runs)
        let total_miles = all_runs.reduce(0) { $0 + $1.actual_distance_miles }

        var candidates: [BadgeID] = []

        // First run
        if all_runs.count == 1 { candidates.append(.first_run) }

        // Streaks
        if streak >= 3  { candidates.append(.streak_3) }
        if streak >= 7  { candidates.append(.streak_7) }
        if streak >= 30 { candidates.append(.streak_30) }

        // Single-run distance milestones
        if run.actual_distance_miles >= 3.1  { candidates.append(.distance_5k) }
        if run.actual_distance_miles >= 6.2  { candidates.append(.distance_10k) }
        if run.actual_distance_miles >= 13.1 { candidates.append(.distance_half) }
        if run.actual_distance_miles >= 26.2 { candidates.append(.distance_full) }

        // Cumulative mileage
        if total_miles >= 50  { candidates.append(.total_50_miles) }
        if total_miles >= 100 { candidates.append(.total_100_miles) }

        // Award only badges not yet earned (idempotency)
        let new_badges = candidates.filter { !existing_ids.contains($0.rawValue) }
        var awarded: [AchievementModel] = []

        for badge in new_badges {
            let achievement = AchievementModel(
                user_id: run.user_id,
                badge_id: badge.rawValue,
                badge_name: badge.display_name,
                earned_at: Date()
            )
            context.insert(achievement)
            awarded.append(achievement)
        }

        if !awarded.isEmpty {
            try? context.save()
        }

        return awarded
    }

    // MARK: - Helpers

    private func fetch_earned_badge_ids(context: ModelContext) -> Set<String> {
        let descriptor = FetchDescriptor<AchievementModel>()
        let all = (try? context.fetch(descriptor)) ?? []
        return Set(all.map { $0.badge_id })
    }

    private func fetch_all_runs(context: ModelContext) -> [CompletedRunModel] {
        let descriptor = FetchDescriptor<CompletedRunModel>(
            sortBy: [SortDescriptor(\.started_at, order: .forward)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    private func compute_streak(runs: [CompletedRunModel]) -> Int {
        let calendar = Calendar.current
        let run_dates = Set(runs.map { calendar.startOfDay(for: $0.started_at) })
        var streak = 0
        var day = calendar.startOfDay(for: Date())
        while run_dates.contains(day) {
            streak += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
        }
        return streak
    }
}

// MARK: - Mock

final class MockAchievementEngine: AchievementEngineProtocol {
    var awarded: [AchievementModel] = []
    func evaluate(after run: CompletedRunModel, context: ModelContext) -> [AchievementModel] {
        awarded
    }
}
