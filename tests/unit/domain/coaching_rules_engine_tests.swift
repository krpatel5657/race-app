import XCTest
@testable import RacePrepShared

/// Tests for CoachingRulesEngine, CueRateLimiter, and SpeechCueService.
final class CoachingRulesEngineTests: XCTestCase {

    private let engine = CoachingRulesEngine()
    private let policy = CoachingPolicy.default

    // MARK: - Pace too fast

    func test_pace_too_fast_fires_when_over_threshold() {
        let update = make_update(current_pace: 480, target_pace: 510) // 480 = 30s faster
        let cues = engine.evaluate(update: update, policy: policy)
        XCTAssertTrue(cues.contains { if case .pace_too_fast(let s) = $0 { return s > 0 } else { return false } })
    }

    func test_pace_too_fast_does_not_fire_within_threshold() {
        // 5 seconds fast — under default 10s threshold
        let update = make_update(current_pace: 505, target_pace: 510)
        let cues = engine.evaluate(update: update, policy: policy)
        XCTAssertFalse(cues.contains { $0.type_key == "pace_too_fast" })
    }

    func test_pace_too_fast_suppressed_when_policy_disabled() {
        let no_fast_policy = CoachingPolicy(
            alert_too_fast: false, alert_too_slow: true, alert_splits: true,
            alert_intervals: true, alert_distance_markers: false, alert_hr_zones: false,
            cue_type: "voice", coaching_style: "supportive",
            minimum_cue_interval_seconds: 30,
            pace_too_fast_threshold_secs: 10, pace_too_slow_threshold_secs: 15
        )
        let update = make_update(current_pace: 480, target_pace: 510)
        let cues = engine.evaluate(update: update, policy: no_fast_policy)
        XCTAssertFalse(cues.contains { $0.type_key == "pace_too_fast" })
    }

    // MARK: - Pace too slow

    func test_pace_too_slow_fires_when_under_threshold() {
        let update = make_update(current_pace: 560, target_pace: 510) // 50s slow
        let cues = engine.evaluate(update: update, policy: policy)
        XCTAssertTrue(cues.contains { $0.type_key == "pace_too_slow" })
    }

    func test_pace_too_slow_does_not_fire_within_tolerance() {
        // 10 seconds slow — under default 15s threshold
        let update = make_update(current_pace: 520, target_pace: 510)
        let cues = engine.evaluate(update: update, policy: policy)
        XCTAssertFalse(cues.contains { $0.type_key == "pace_too_slow" })
    }

    func test_pace_too_slow_suppressed_when_policy_disabled() {
        let no_slow_policy = CoachingPolicy(
            alert_too_fast: true, alert_too_slow: false, alert_splits: true,
            alert_intervals: true, alert_distance_markers: false, alert_hr_zones: false,
            cue_type: "voice", coaching_style: "supportive",
            minimum_cue_interval_seconds: 30,
            pace_too_fast_threshold_secs: 10, pace_too_slow_threshold_secs: 15
        )
        let update = make_update(current_pace: 560, target_pace: 510)
        let cues = engine.evaluate(update: update, policy: no_slow_policy)
        XCTAssertFalse(cues.contains { $0.type_key == "pace_too_slow" })
    }

    // MARK: - Split detection

    func test_split_fires_on_mile_boundary_crossing() {
        let update = make_update(current_pace: 510, target_pace: 510,
                                  distance: 1.05, previous_distance: 0.98)
        let cues = engine.evaluate(update: update, policy: policy)
        XCTAssertTrue(cues.contains { $0.type_key == "split_complete" })
    }

    func test_split_does_not_fire_within_same_mile() {
        let update = make_update(current_pace: 510, target_pace: 510,
                                  distance: 0.5, previous_distance: 0.3)
        let cues = engine.evaluate(update: update, policy: policy)
        XCTAssertFalse(cues.contains { $0.type_key == "split_complete" })
    }

    func test_split_carries_correct_split_number() {
        let update = make_update(current_pace: 510, target_pace: 510,
                                  distance: 3.02, previous_distance: 2.97)
        let cues = engine.evaluate(update: update, policy: policy)
        if case .split_complete(let n, _) = cues.first(where: { $0.type_key == "split_complete" }) {
            XCTAssertEqual(n, 3)
        } else {
            XCTFail("Expected split_complete cue")
        }
    }

    // MARK: - Heart rate zone change

    func test_hr_zone_change_fires_on_zone_transition() {
        let update = make_update(current_pace: 510, target_pace: 510,
                                  hr_zone: .zone4, prev_hr_zone: .zone3)
        let hr_policy = CoachingPolicy(
            alert_too_fast: false, alert_too_slow: false, alert_splits: false,
            alert_intervals: false, alert_distance_markers: false, alert_hr_zones: true,
            cue_type: "voice", coaching_style: "supportive",
            minimum_cue_interval_seconds: 30,
            pace_too_fast_threshold_secs: 10, pace_too_slow_threshold_secs: 15
        )
        let cues = engine.evaluate(update: update, policy: hr_policy)
        XCTAssertTrue(cues.contains { $0.type_key == "hr_zone_change" })
    }

    func test_hr_zone5_appends_safety_critical() {
        let update = make_update(current_pace: 510, target_pace: 510,
                                  hr_zone: .zone5, prev_hr_zone: .zone4)
        let hr_policy = CoachingPolicy(
            alert_too_fast: false, alert_too_slow: false, alert_splits: false,
            alert_intervals: false, alert_distance_markers: false, alert_hr_zones: true,
            cue_type: "voice", coaching_style: "supportive",
            minimum_cue_interval_seconds: 30,
            pace_too_fast_threshold_secs: 10, pace_too_slow_threshold_secs: 15
        )
        let cues = engine.evaluate(update: update, policy: hr_policy)
        XCTAssertTrue(cues.contains { $0.is_safety_critical })
    }

    func test_hr_zone_no_change_does_not_fire() {
        let update = make_update(current_pace: 510, target_pace: 510,
                                  hr_zone: .zone3, prev_hr_zone: .zone3)
        let hr_policy = CoachingPolicy(
            alert_too_fast: false, alert_too_slow: false, alert_splits: false,
            alert_intervals: false, alert_distance_markers: false, alert_hr_zones: true,
            cue_type: "voice", coaching_style: "supportive",
            minimum_cue_interval_seconds: 30,
            pace_too_fast_threshold_secs: 10, pace_too_slow_threshold_secs: 15
        )
        let cues = engine.evaluate(update: update, policy: hr_policy)
        XCTAssertFalse(cues.contains { $0.type_key == "hr_zone_change" })
    }

    // MARK: - Distance markers

    func test_distance_marker_fires_at_half_mile_boundary() {
        let marker_policy = CoachingPolicy(
            alert_too_fast: false, alert_too_slow: false, alert_splits: false,
            alert_intervals: false, alert_distance_markers: true, alert_hr_zones: false,
            cue_type: "voice", coaching_style: "supportive",
            minimum_cue_interval_seconds: 30,
            pace_too_fast_threshold_secs: 10, pace_too_slow_threshold_secs: 15
        )
        let update = make_update(current_pace: 510, target_pace: 510,
                                  distance: 1.52, previous_distance: 1.47)
        let cues = engine.evaluate(update: update, policy: marker_policy)
        XCTAssertTrue(cues.contains { $0.type_key == "distance_marker" })
    }

    // MARK: - No cues when target pace is zero

    func test_no_pace_cues_when_target_pace_zero() {
        let update = make_update(current_pace: 510, target_pace: 0)
        let cues = engine.evaluate(update: update, policy: policy)
        XCTAssertFalse(cues.contains { $0.type_key == "pace_too_fast" || $0.type_key == "pace_too_slow" })
    }
}

// MARK: - CueRateLimiter tests

final class CueRateLimiterTests: XCTestCase {

    func test_first_occurrence_is_always_allowed() {
        let limiter = CueRateLimiter(minimum_interval_seconds: 30)
        let cues: [CoachingCue] = [.pace_too_slow(seconds_under: 20)]
        let filtered = limiter.filter(cues)
        XCTAssertEqual(filtered.count, 1)
    }

    func test_same_cue_within_interval_is_suppressed() {
        let limiter = CueRateLimiter(minimum_interval_seconds: 30)
        let cues: [CoachingCue] = [.pace_too_slow(seconds_under: 20)]
        let now = Date()
        _ = limiter.filter(cues, now: now)
        let filtered = limiter.filter(cues, now: now.addingTimeInterval(15)) // 15s later
        XCTAssertEqual(filtered.count, 0)
    }

    func test_same_cue_after_interval_is_allowed() {
        let limiter = CueRateLimiter(minimum_interval_seconds: 30)
        let cues: [CoachingCue] = [.pace_too_slow(seconds_under: 20)]
        let now = Date()
        _ = limiter.filter(cues, now: now)
        let filtered = limiter.filter(cues, now: now.addingTimeInterval(31)) // 31s later
        XCTAssertEqual(filtered.count, 1)
    }

    func test_safety_critical_always_bypasses_rate_limiter() {
        let limiter = CueRateLimiter(minimum_interval_seconds: 30)
        let cues: [CoachingCue] = [.safety_critical(message: "Heart rate very high.")]
        let now = Date()
        _ = limiter.filter(cues, now: now)
        let filtered = limiter.filter(cues, now: now.addingTimeInterval(1)) // 1s later
        XCTAssertEqual(filtered.count, 1, "Safety critical must bypass the 30s rate limit")
    }

    func test_different_cue_types_have_independent_rate_limits() {
        let limiter = CueRateLimiter(minimum_interval_seconds: 30)
        let now = Date()
        _ = limiter.filter([.pace_too_fast(seconds_over: 20)], now: now)
        // pace_too_slow is a different key — should be allowed immediately
        let filtered = limiter.filter([.pace_too_slow(seconds_under: 20)], now: now.addingTimeInterval(5))
        XCTAssertEqual(filtered.count, 1)
    }

    func test_reset_all_clears_state() {
        let limiter = CueRateLimiter(minimum_interval_seconds: 30)
        let cues: [CoachingCue] = [.pace_too_slow(seconds_under: 20)]
        let now = Date()
        _ = limiter.filter(cues, now: now)
        limiter.reset_all()
        let filtered = limiter.filter(cues, now: now.addingTimeInterval(5))
        XCTAssertEqual(filtered.count, 1, "After reset_all, first fire should be allowed again")
    }
}

// MARK: - SpeechCueService mock tests

final class SpeechCueServiceTests: XCTestCase {

    func test_mock_records_spoken_cue() {
        let mock = MockSpeechCueService()
        mock.speak(.pace_too_slow(seconds_under: 30), style: "supportive")
        XCTAssertEqual(mock.spoken_cues.count, 1)
        XCTAssertEqual(mock.spoken_cues.first?.type_key, "pace_too_slow")
    }

    func test_mock_records_stop() {
        let mock = MockSpeechCueService()
        mock.stop()
        XCTAssertTrue(mock.stop_called)
    }
}

// MARK: - HeartRateZone tests

final class HeartRateZoneTests: XCTestCase {

    func test_zone_boundaries_at_180_max_hr() {
        let max: Double = 180
        XCTAssertEqual(HeartRateZone.zone(for: 100, max_hr: max), .zone1) // 55.6%
        XCTAssertEqual(HeartRateZone.zone(for: 112, max_hr: max), .zone2) // 62.2%
        XCTAssertEqual(HeartRateZone.zone(for: 135, max_hr: max), .zone3) // 75%
        XCTAssertEqual(HeartRateZone.zone(for: 158, max_hr: max), .zone4) // 87.8%
        XCTAssertEqual(HeartRateZone.zone(for: 165, max_hr: max), .zone5) // 91.7%
    }

    func test_max_hr_tanaka_formula_age_30() {
        // 208 - 0.7 * 30 = 187
        XCTAssertEqual(HeartRateZone.max_hr(age: 30), 187.0, accuracy: 0.1)
    }

    func test_max_hr_from_age_range_25_34() {
        // midpoint 30 → 208 - 0.7 * 30 = 187
        XCTAssertEqual(HeartRateZone.max_hr_from_age_range("25-34"), 187.0, accuracy: 0.1)
    }

    func test_max_hr_from_unknown_range_uses_age_35() {
        // unknown → defaults to 35 → 208 - 0.7 * 35 = 183.5
        XCTAssertEqual(HeartRateZone.max_hr_from_age_range("unknown"), 183.5, accuracy: 0.1)
    }
}

// MARK: - Helpers

private func make_update(
    current_pace: Double,
    target_pace: Double,
    distance: Double = 0.5,
    previous_distance: Double = 0.3,
    hr_zone: HeartRateZone? = nil,
    prev_hr_zone: HeartRateZone? = nil
) -> RunUpdate {
    RunUpdate(
        current_pace_secs_per_mile: current_pace,
        target_pace_secs_per_mile: target_pace,
        pace_tolerance_secs: 15,
        distance_miles: distance,
        elapsed_seconds: 300,
        heart_rate_bpm: nil,
        current_segment_index: nil,
        heart_rate_zone: hr_zone,
        previous_hr_zone: prev_hr_zone,
        previous_distance_miles: previous_distance
    )
}
