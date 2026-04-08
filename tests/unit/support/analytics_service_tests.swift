import XCTest
@testable import RacePrepShared

final class AnalyticsServiceTests: XCTestCase {

    func test_mock_records_tracked_event() {
        let mock = MockAnalyticsService()
        mock.track(.run_started(has_planned_workout: true))
        XCTAssertEqual(mock.tracked.count, 1)
        XCTAssertEqual(mock.tracked.first?.name, "run_started")
    }

    func test_run_completed_event_has_correct_properties() {
        let event = AnalyticsEvent.run_completed(distance_miles: 3.1, duration_seconds: 1800, was_planned: true)
        let props = event.properties
        XCTAssertEqual(props["distance_miles"] as? Double, 3.1)
        XCTAssertEqual(props["duration_seconds"] as? Int, 1800)
        XCTAssertEqual(props["was_planned"] as? Bool, true)
    }

    func test_achievement_event_carries_badge_id() {
        let event = AnalyticsEvent.achievement_earned(badge_id: "first_run")
        XCTAssertEqual(event.properties["badge_id"] as? String, "first_run")
    }

    func test_identify_sets_user_id() {
        let mock = MockAnalyticsService()
        mock.identify(user_id: "user-abc-123")
        XCTAssertEqual(mock.identified_id, "user-abc-123")
    }

    func test_reset_clears_tracked_events() {
        let mock = MockAnalyticsService()
        mock.track(.preference_updated_nlp)
        mock.reset()
        XCTAssertEqual(mock.tracked.count, 0)
        XCTAssertNil(mock.identified_id)
    }

    func test_all_events_have_unique_names() {
        let all_events: [AnalyticsEvent] = [
            .onboarding_completed(experience_level: "beginner"),
            .goal_created(race_type: "5k", weeks_to_race: 8),
            .plan_generated(weeks_total: 8, experience_level: "beginner"),
            .run_started(has_planned_workout: false),
            .run_completed(distance_miles: 3.0, duration_seconds: 1800, was_planned: false),
            .coaching_cue_triggered(cue_type: "pace_too_slow", coaching_style: "supportive"),
            .preference_updated_nlp,
            .preference_updated_settings,
            .achievement_earned(badge_id: "first_run"),
            .plan_adapted(reason: "missed_workouts", missed_count: 1),
            .feasibility_result(result: "green", race_type: "5k"),
        ]
        let names = all_events.map { $0.name }
        let unique_names = Set(names)
        XCTAssertEqual(names.count, unique_names.count, "Each AnalyticsEvent case must have a unique name")
    }
}
