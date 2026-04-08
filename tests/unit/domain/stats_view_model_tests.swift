import XCTest
import SwiftData
@testable import RacePrepShared

final class StatsViewModelTests: XCTestCase {

    private var container: ModelContainer!

    override func setUp() {
        super.setUp()
        let schema = Schema(RacePrepSchemaV1.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        container = try! ModelContainer(for: schema, configurations: [config])
    }

    // MARK: - Weekly mileage boundary

    @MainActor
    func test_weekly_mileage_counts_only_runs_in_week() async {
        let context = container.mainContext
        let calendar = Calendar.current

        // Run exactly 7 days ago (should be in previous week)
        let old_date = calendar.date(byAdding: .day, value: -7, to: Date())!
        let old_run = make_run(distance: 10.0, date: old_date)
        context.insert(old_run)

        // Run today
        let today_run = make_run(distance: 3.0, date: Date())
        context.insert(today_run)
        try? context.save()

        let vm = StatsViewModel(context: context)
        await vm.load()

        // The current week should have 3 miles, not 13
        let this_week = vm.weekly_mileage.last
        XCTAssertNotNil(this_week)
        XCTAssertEqual(this_week?.miles ?? 0, 3.0, accuracy: 0.01)
    }

    // MARK: - Streak calculation

    @MainActor
    func test_streak_is_zero_with_no_runs() async {
        let context = container.mainContext
        let vm = StatsViewModel(context: context)
        await vm.load()
        XCTAssertEqual(vm.current_streak, 0)
    }

    @MainActor
    func test_streak_counts_consecutive_days() async {
        let context = container.mainContext
        let calendar = Calendar.current

        for days_ago in 0...2 {
            let date = calendar.date(byAdding: .day, value: -days_ago, to: Date())!
            let run = make_run(distance: 3.0, date: date)
            context.insert(run)
        }
        try? context.save()

        let vm = StatsViewModel(context: context)
        await vm.load()
        XCTAssertEqual(vm.current_streak, 3)
    }

    @MainActor
    func test_streak_resets_on_gap() async {
        let context = container.mainContext
        let calendar = Calendar.current

        // Run today and 2 days ago — gap on yesterday breaks streak
        for days_ago in [0, 2] {
            let date = calendar.date(byAdding: .day, value: -days_ago, to: Date())!
            context.insert(make_run(distance: 3.0, date: date))
        }
        try? context.save()

        let vm = StatsViewModel(context: context)
        await vm.load()
        XCTAssertEqual(vm.current_streak, 1, "Gap on yesterday should reset streak to 1")
    }

    // MARK: - Completion rate excludes rest days

    @MainActor
    func test_completion_rate_excludes_rest_day_workouts() async {
        let context = container.mainContext
        let past = Calendar.current.date(byAdding: .day, value: -1, to: Date())!

        // 1 easy workout completed
        let easy = WorkoutModel(
            week_id: "w1", user_id: "u1", day_of_week: 1,
            workout_type: "easy", scheduled_date: past
        )
        easy.is_completed = true
        context.insert(easy)

        // 1 rest day (should be excluded from denominator)
        let rest = WorkoutModel(
            week_id: "w1", user_id: "u1", day_of_week: 2,
            workout_type: "rest", scheduled_date: past
        )
        context.insert(rest)
        try? context.save()

        let vm = StatsViewModel(context: context)
        await vm.load()

        // 1 completed out of 1 non-rest = 100%
        XCTAssertEqual(vm.completion_rate, 1.0, accuracy: 0.01)
    }

    // MARK: - Pace trend sign

    @MainActor
    func test_pace_trend_has_correct_number_of_points() async {
        let context = container.mainContext

        for i in 0..<5 {
            let date = Calendar.current.date(byAdding: .day, value: -i, to: Date())!
            context.insert(make_run(distance: 3.0, date: date))
        }
        try? context.save()

        let vm = StatsViewModel(context: context)
        await vm.load()
        XCTAssertEqual(vm.pace_trend.count, 5)
    }

    // MARK: - Personal records

    @MainActor
    func test_personal_record_for_5k_is_fastest_pace() async {
        let context = container.mainContext

        // Slow 5K
        let slow = make_run(distance: 3.1, date: Date(), duration_secs: 2100) // 35 min
        context.insert(slow)

        // Fast 5K
        let fast = make_run(distance: 3.1, date: Date(), duration_secs: 1500) // 25 min
        context.insert(fast)
        try? context.save()

        let vm = StatsViewModel(context: context)
        await vm.load()

        let pr = vm.personal_records.first { $0.distance_label == "5K" }
        XCTAssertNotNil(pr)
        // Faster PR pace = lower secs per mile
        let fast_pace = 1500.0 / 3.1
        XCTAssertEqual(pr?.pace_secs_per_mile ?? 0, fast_pace, accuracy: 1.0)
    }

    // MARK: - Helpers

    private func make_run(
        distance: Double,
        date: Date,
        duration_secs: Int = 1800
    ) -> CompletedRunModel {
        CompletedRunModel(
            user_id: "test-user",
            started_at: date,
            ended_at: date.addingTimeInterval(TimeInterval(duration_secs)),
            actual_distance_miles: distance,
            actual_duration_seconds: duration_secs,
            workout_id: nil,
            route_polyline: nil
        )
    }
}
