import XCTest

/// Tests for PreferencePatchDTO application and validation.
final class PreferencePatchTests: XCTestCase {

    // MARK: - Patch application

    func test_patch_changes_only_specified_fields() {
        let model = make_default_preferences()
        let patch = PreferencePatchDTO(alert_too_fast: false)

        patch.apply(to: model)

        XCTAssertFalse(model.alert_too_fast,  "alert_too_fast should be changed")
        XCTAssertTrue(model.alert_too_slow,   "alert_too_slow should be unchanged")
        XCTAssertTrue(model.alert_splits,     "alert_splits should be unchanged")
        XCTAssertEqual(model.cue_type, "voice", "cue_type should be unchanged")
        XCTAssertEqual(model.coaching_style, "supportive", "coaching_style should be unchanged")
    }

    func test_empty_patch_changes_nothing() {
        let model = make_default_preferences()
        let original_style = model.coaching_style
        let patch = PreferencePatchDTO()

        patch.apply(to: model)

        XCTAssertEqual(model.coaching_style, original_style)
        XCTAssertTrue(model.alert_too_fast)
        XCTAssertTrue(model.alert_too_slow)
    }

    func test_patch_updates_multiple_fields() {
        let model = make_default_preferences()
        let patch = PreferencePatchDTO(
            alert_too_fast: false,
            cue_type: "haptic",
            cue_frequency_seconds: 60
        )

        patch.apply(to: model)

        XCTAssertFalse(model.alert_too_fast)
        XCTAssertEqual(model.cue_type, "haptic")
        XCTAssertEqual(model.cue_frequency_seconds, 60)
        XCTAssertTrue(model.alert_too_slow, "unchanged field should remain true")
    }

    // MARK: - is_empty

    func test_empty_patch_is_empty() {
        let patch = PreferencePatchDTO()
        XCTAssertTrue(patch.is_empty)
    }

    func test_non_empty_patch_is_not_empty() {
        let patch = PreferencePatchDTO(alert_too_fast: false)
        XCTAssertFalse(patch.is_empty)
    }

    // MARK: - diff_description

    func test_diff_description_shows_changed_fields_only() {
        let current = CoachingPreferencesDTO(
            alert_too_fast: true, alert_too_slow: true, alert_splits: true,
            alert_intervals: true, alert_distance_markers: false, alert_hr_zones: false,
            cue_type: "voice", coaching_style: "supportive", cue_frequency_seconds: 30
        )
        let patch = PreferencePatchDTO(alert_too_fast: false, coaching_style: "minimal")

        let diff = patch.diff_description(against: current)

        XCTAssertEqual(diff.count, 2)
        XCTAssertTrue(diff.contains(where: { $0.contains("Pace-too-fast alerts") }))
        XCTAssertTrue(diff.contains(where: { $0.contains("Coaching style") }))
    }

    func test_diff_description_empty_when_no_changes() {
        let current = CoachingPreferencesDTO(
            alert_too_fast: true, alert_too_slow: true, alert_splits: true,
            alert_intervals: true, alert_distance_markers: false, alert_hr_zones: false,
            cue_type: "voice", coaching_style: "supportive", cue_frequency_seconds: 30
        )
        let patch = PreferencePatchDTO(alert_too_fast: true) // same value

        let diff = patch.diff_description(against: current)
        XCTAssertTrue(diff.isEmpty)
    }

    // MARK: - JSON decode safety

    func test_decoding_unknown_keys_does_not_crash() {
        let json = """
        {"alert_too_fast": false, "unknown_future_key": true, "another_unknown": 42}
        """.data(using: .utf8)!

        XCTAssertNoThrow(try JSONDecoder().decode(PreferencePatchDTO.self, from: json))
    }

    func test_decoding_empty_json_object_succeeds() {
        let json = "{}".data(using: .utf8)!
        let patch = try? JSONDecoder().decode(PreferencePatchDTO.self, from: json)
        XCTAssertNotNil(patch)
        XCTAssertTrue(patch!.is_empty)
    }

    // MARK: - Helpers

    private func make_default_preferences() -> CoachingPreferencesModel {
        let model = CoachingPreferencesModel(user_id: "test-user")
        model.alert_too_fast = true
        model.alert_too_slow = true
        model.alert_splits = true
        model.cue_type = "voice"
        model.coaching_style = "supportive"
        model.cue_frequency_seconds = 30
        return model
    }
}
