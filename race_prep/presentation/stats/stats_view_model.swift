import Foundation
import SwiftData

// MARK: - Data shapes

struct WeeklyMileagePoint: Identifiable {
    let id = UUID()
    let week_start: Date
    let miles: Double
}

struct PaceTrendPoint: Identifiable {
    let id = UUID()
    let date: Date
    let pace_secs_per_mile: Double
}

struct ZoneDistribution: Identifiable {
    let id = UUID()
    let zone: HeartRateZone
    let minutes: Double
}

struct PersonalRecord: Identifiable {
    let id = UUID()
    let distance_label: String
    let pace_secs_per_mile: Double
    let date: Date
}

// MARK: - ViewModel

@MainActor
final class StatsViewModel: ObservableObject {
    @Published var weekly_mileage: [WeeklyMileagePoint] = []
    @Published var pace_trend: [PaceTrendPoint] = []
    @Published var completion_rate: Double = 0     // 0.0 – 1.0
    @Published var current_streak: Int = 0         // consecutive days with at least one run
    @Published var personal_records: [PersonalRecord] = []
    @Published var is_loading = false

    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func load() {
        is_loading = true
        Task {
            await compute_stats()
            is_loading = false
        }
    }

    // MARK: - Computation

    private func compute_stats() async {
        let runs = fetch_completed_runs()
        weekly_mileage = compute_weekly_mileage(runs: runs)
        pace_trend = compute_pace_trend(runs: runs)
        current_streak = compute_streak(runs: runs)
        completion_rate = compute_completion_rate()
        personal_records = compute_personal_records(runs: runs)
    }

    // MARK: - Weekly mileage (last 12 weeks)

    private func compute_weekly_mileage(runs: [CompletedRunModel]) -> [WeeklyMileagePoint] {
        let calendar = Calendar.current
        let now = Date()
        return (0..<12).reversed().compactMap { weeks_ago -> WeeklyMileagePoint? in
            guard let week_start = calendar.date(byAdding: .weekOfYear, value: -weeks_ago, to: now)
                    .map({ calendar.startOfWeek(for: $0) }),
                  let week_end = calendar.date(byAdding: .day, value: 7, to: week_start)
            else { return nil }
            let miles = runs
                .filter { $0.started_at >= week_start && $0.started_at < week_end }
                .reduce(0) { $0 + $1.actual_distance_miles }
            return WeeklyMileagePoint(week_start: week_start, miles: miles)
        }
    }

    // MARK: - Pace trend (last 30 runs, linear regression slope determines direction)

    private func compute_pace_trend(runs: [CompletedRunModel]) -> [PaceTrendPoint] {
        runs.suffix(30)
            .filter { $0.actual_distance_miles > 0 && $0.actual_duration_seconds > 0 }
            .map { run in
                let pace = Double(run.actual_duration_seconds) / run.actual_distance_miles
                return PaceTrendPoint(date: run.started_at, pace_secs_per_mile: pace)
            }
    }

    // MARK: - Streak (consecutive calendar days with at least one run)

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

    // MARK: - Plan completion rate (scheduled workouts that are not rest days)

    private func compute_completion_rate() -> Double {
        let descriptor = FetchDescriptor<WorkoutModel>(
            predicate: #Predicate { $0.workout_type != "rest" &&
                                    $0.scheduled_date < Date() }
        )
        let all = (try? context.fetch(descriptor)) ?? []
        guard !all.isEmpty else { return 0 }
        let completed = all.filter { $0.is_completed }.count
        return Double(completed) / Double(all.count)
    }

    // MARK: - Personal records (best average pace per distance bucket)

    private func compute_personal_records(runs: [CompletedRunModel]) -> [PersonalRecord] {
        let buckets: [(label: String, min_miles: Double, max_miles: Double)] = [
            ("1 mile",  0.9,  1.1),
            ("5K",      3.0,  3.3),
            ("10K",     6.0,  6.4),
            ("Half",   12.9, 13.5),
            ("Marathon",26.0, 26.5),
        ]
        return buckets.compactMap { bucket in
            let eligible = runs.filter {
                $0.actual_distance_miles >= bucket.min_miles &&
                $0.actual_distance_miles <= bucket.max_miles &&
                $0.actual_duration_seconds > 0
            }
            guard let best = eligible.min(by: {
                ($0.actual_duration_seconds / $0.actual_distance_miles) <
                ($1.actual_duration_seconds / $1.actual_distance_miles)
            }) else { return nil }
            return PersonalRecord(
                distance_label: bucket.label,
                pace_secs_per_mile: Double(best.actual_duration_seconds) / best.actual_distance_miles,
                date: best.started_at
            )
        }
    }

    // MARK: - Fetch helpers

    private func fetch_completed_runs() -> [CompletedRunModel] {
        let descriptor = FetchDescriptor<CompletedRunModel>(
            sortBy: [SortDescriptor(\.started_at, order: .forward)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }
}

// MARK: - Calendar extension

private extension Calendar {
    func startOfWeek(for date: Date) -> Date {
        let comps = dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return self.date(from: comps) ?? date
    }
}
