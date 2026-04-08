import XCTest
import SwiftData
@testable import RacePrepShared

/// Tests for the NLP preference parsing flow and PolicyEvaluator.
/// Uses MockNLPParserClient to avoid network calls.
final class NLPPreferenceTests: XCTestCase {

    private var container: ModelContainer!

    override func setUp() {
        super.setUp()
        let schema = Schema(RacePrepSchemaV1.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        container = try! ModelContainer(for: schema, configurations: [config])
    }

    // MARK: - Core acceptance criterion

    @MainActor
    func test_only_tell_me_when_too_slow_sets_correct_patch() async throws {
        // Simulates: "Only tell me when I am going too slow"
        // Expected patch: alert_too_fast = false, alert_too_slow = true (unchanged or confirmed)
        let patch = PreferencePatchDTO(
            alert_too_fast: false,
            alert_too_slow: true,
            alert_splits: nil,
            alert_intervals: nil,
            alert_distance_markers: nil,
            alert_hr_zones: nil,
            cue_type: nil,
            coaching_style: nil,
            minimum_cue_interval_seconds: nil,
            pace_too_fast_threshold_secs: nil,
            pace_too_slow_threshold_secs: nil
        )

        let prefs = make_preferences(context: container.mainContext)
        patch.apply(to: prefs)

        XCTAssertFalse(prefs.alert_too_fast, "alert_too_fast must be false after NLP patch")
        XCTAssertTrue(prefs.alert_too_slow, "alert_too_slow must remain true after NLP patch")
    }

    @MainActor
    func test_patch_is_not_empty_when_changes_exist() {
        let patch = PreferencePatchDTO(
            alert_too_fast: false,
            alert_too_slow: nil,
            alert_splits: nil, alert_intervals: nil,
            alert_distance_markers: nil, alert_hr_zones: nil,
            cue_type: nil, coaching_style: nil,
            minimum_cue_interval_seconds: nil,
            pace_too_fast_threshold_secs: nil,
            pace_too_slow_threshold_secs: nil
        )
        XCTAssertFalse(patch.is_empty)
    }

    @MainActor
    func test_patch_is_empty_when_all_nil() {
        let patch = PreferencePatchDTO(
            alert_too_fast: nil, alert_too_slow: nil,
            alert_splits: nil, alert_intervals: nil,
            alert_distance_markers: nil, alert_hr_zones: nil,
            cue_type: nil, coaching_style: nil,
            minimum_cue_interval_seconds: nil,
            pace_too_fast_threshold_secs: nil,
            pace_too_slow_threshold_secs: nil
        )
        XCTAssertTrue(patch.is_empty)
    }

    @MainActor
    func test_diff_description_lists_changed_fields() {
        let patch = PreferencePatchDTO(
            alert_too_fast: false,
            alert_too_slow: nil,
            alert_splits: nil, alert_intervals: nil,
            alert_distance_markers: nil, alert_hr_zones: nil,
            cue_type: "haptic",
            coaching_style: nil,
            minimum_cue_interval_seconds: nil,
            pace_too_fast_threshold_secs: nil,
            pace_too_slow_threshold_secs: nil
        )
        let desc = patch.diff_description
        XCTAssertFalse(desc.isEmpty)
        XCTAssertTrue(desc.contains(where: { $0.contains("alert_too_fast") || $0.contains("fast") }),
                      "diff_description should mention the changed field")
    }

    // MARK: - PolicyEvaluator

    @MainActor
    func test_policy_evaluator_maps_preferences_to_policy() {
        let prefs = make_preferences(context: container.mainContext)
        prefs.alert_too_fast = false
        prefs.alert_too_slow = true
        prefs.coaching_style = "drill_sergeant"

        let policy = PolicyEvaluator.evaluate(preferences: prefs)
        XCTAssertFalse(policy.alert_too_fast)
        XCTAssertTrue(policy.alert_too_slow)
        XCTAssertEqual(policy.coaching_style, "drill_sergeant")
    }

    // MARK: - VM integration

    @MainActor
    func test_vm_confirm_patch_applies_and_saves() async {
        let context = container.mainContext
        let prefs = make_preferences(context: context)

        let mock_client = MockNLPParserClient()
        mock_client.result = .success(PreferencePatchDTO(
            alert_too_fast: false,
            alert_too_slow: nil,
            alert_splits: nil, alert_intervals: nil,
            alert_distance_markers: nil, alert_hr_zones: nil,
            cue_type: nil, coaching_style: nil,
            minimum_cue_interval_seconds: nil,
            pace_too_fast_threshold_secs: nil,
            pace_too_slow_threshold_secs: nil
        ))

        let vm = CoachingPreferencesViewModel(
            preferences: prefs,
            context: context,
            nlp_client: mock_client,
            sync_service: MockSyncService()
        )
        vm.nlp_input = "Don't tell me when I'm going too fast"
        vm.submit_nlp_input()

        // Allow async to settle
        try? await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertNotNil(vm.pending_patch)
        vm.confirm_patch()
        XCTAssertFalse(prefs.alert_too_fast)
        XCTAssertNil(vm.pending_patch)
    }

    @MainActor
    func test_vm_discard_patch_does_not_apply_changes() async {
        let context = container.mainContext
        let prefs = make_preferences(context: context)
        let original_alert_too_fast = prefs.alert_too_fast

        let mock_client = MockNLPParserClient()
        let vm = CoachingPreferencesViewModel(
            preferences: prefs,
            context: context,
            nlp_client: mock_client,
            sync_service: MockSyncService()
        )
        vm.nlp_input = "Stop telling me when I'm fast"
        vm.submit_nlp_input()
        try? await Task.sleep(nanoseconds: 100_000_000)

        vm.discard_patch()
        XCTAssertNil(vm.pending_patch)
        XCTAssertEqual(prefs.alert_too_fast, original_alert_too_fast,
                       "Discarding patch must not change preferences")
    }

    // MARK: - Helpers

    @MainActor
    private func make_preferences(context: ModelContext) -> CoachingPreferencesModel {
        let prefs = CoachingPreferencesModel(user_id: "test-user")
        context.insert(prefs)
        return prefs
    }
}
