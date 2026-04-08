import XCTest
import SwiftData
@testable import RacePrepShared

final class AchievementEngineTests: XCTestCase {

    private var container: ModelContainer!
    private var engine: AchievementEngine!

    override func setUp() {
        super.setUp()
        let schema = Schema(RacePrepSchemaV1.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        container = try! ModelContainer(for: schema, configurations: [config])
        engine = AchievementEngine()
    }

    // MARK: - First run badge

    @MainActor
    func test_first_run_badge_awarded_on_first_run() {
        let context = container.mainContext
        let run = insert_run(distance: 3.0, context: context)
        let awarded = engine.evaluate(after: run, context: context)
        XCTAssertTrue(awarded.map { $0.badge_id }.contains(BadgeID.first_run.rawValue))
    }

    @MainActor
    func test_first_run_badge_not_awarded_twice() {
        let context = container.mainContext
        let run1 = insert_run(distance: 3.0, context: context)
        engine.evaluate(after: run1, context: context)

        let run2 = insert_run(distance: 3.0, context: context)
        let second_award = engine.evaluate(after: run2, context: context)
        XCTAssertFalse(second_award.map { $0.badge_id }.contains(BadgeID.first_run.rawValue),
                       "first_run badge must not be awarded twice")
    }

    // MARK: - Distance badges

    @MainActor
    func test_5k_badge_awarded_for_3_1_mile_run() {
        let context = container.mainContext
        let run = insert_run(distance: 3.1, context: context)
        let awarded = engine.evaluate(after: run, context: context)
        XCTAssertTrue(awarded.map { $0.badge_id }.contains(BadgeID.distance_5k.rawValue))
    }

    @MainActor
    func test_half_marathon_badge_awarded_for_13_1_miles() {
        let context = container.mainContext
        let run = insert_run(distance: 13.1, context: context)
        let awarded = engine.evaluate(after: run, context: context)
        XCTAssertTrue(awarded.map { $0.badge_id }.contains(BadgeID.distance_half.rawValue))
    }

    @MainActor
    func test_short_run_does_not_award_distance_badges() {
        let context = container.mainContext
        let run = insert_run(distance: 1.5, context: context)
        let awarded = engine.evaluate(after: run, context: context)
        let distance_badges: [String] = [
            BadgeID.distance_5k.rawValue, BadgeID.distance_10k.rawValue,
            BadgeID.distance_half.rawValue, BadgeID.distance_full.rawValue
        ]
        XCTAssertFalse(awarded.map { $0.badge_id }.contains(where: { distance_badges.contains($0) }))
    }

    // MARK: - Cumulative mileage

    @MainActor
    func test_50_mile_club_awarded_when_cumulative_crosses_threshold() {
        let context = container.mainContext
        // Insert 9 runs of 5 miles each = 45 miles
        for _ in 0..<9 { insert_run(distance: 5.0, context: context) }
        // 10th run crosses 50 miles
        let run = insert_run(distance: 5.1, context: context)
        let awarded = engine.evaluate(after: run, context: context)
        XCTAssertTrue(awarded.map { $0.badge_id }.contains(BadgeID.total_50_miles.rawValue))
    }

    // MARK: - Idempotency

    @MainActor
    func test_badges_are_not_duplicated_across_multiple_evaluations() {
        let context = container.mainContext
        let run1 = insert_run(distance: 3.1, context: context)
        engine.evaluate(after: run1, context: context)
        let run2 = insert_run(distance: 3.1, context: context)
        engine.evaluate(after: run2, context: context)

        let descriptor = FetchDescriptor<AchievementModel>(
            predicate: #Predicate { $0.badge_id == "distance_5k" }
        )
        let count = (try? context.fetch(descriptor))?.count ?? 0
        XCTAssertEqual(count, 1, "distance_5k must be awarded exactly once")
    }

    // MARK: - Helpers

    @MainActor
    @discardableResult
    private func insert_run(distance: Double, context: ModelContext) -> CompletedRunModel {
        let run = CompletedRunModel(
            user_id: "test-user",
            started_at: Date(),
            ended_at: Date().addingTimeInterval(3600),
            actual_distance_miles: distance,
            actual_duration_seconds: 3600,
            workout_id: nil,
            route_polyline: nil
        )
        context.insert(run)
        try? context.save()
        return run
    }
}
