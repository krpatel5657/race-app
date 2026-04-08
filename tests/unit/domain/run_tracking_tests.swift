import XCTest
import CoreLocation
import SwiftData
@testable import RacePrepShared

/// Tests for RunTrackingViewModel state machine and metrics.
final class RunTrackingViewModelTests: XCTestCase {

    private var container: ModelContainer!

    override func setUp() {
        super.setUp()
        let schema = Schema(RacePrepSchemaV1.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        container = try! ModelContainer(for: schema, configurations: [config])
    }

    // MARK: - State machine

    @MainActor
    func test_initial_state_is_idle() {
        let vm = make_vm()
        XCTAssertEqual(vm.state, .idle)
    }

    @MainActor
    func test_start_transitions_to_waiting_for_gps() {
        let vm = make_vm()
        vm.start_run()
        XCTAssertEqual(vm.state, .waiting_for_gps)
    }

    @MainActor
    func test_first_gps_fix_transitions_to_active() {
        let (vm, mock_gps) = make_vm_with_mock_gps()
        vm.start_run()
        // Simulate GPS fix by triggering the callback
        let location = CLLocation(latitude: 37.7749, longitude: -122.4194)
        mock_gps.on_location_update?(location)
        // Allow MainActor to process
        XCTAssertEqual(vm.state, .active)
    }

    @MainActor
    func test_pause_from_active_transitions_to_paused() {
        let (vm, mock_gps) = make_vm_with_mock_gps()
        vm.start_run()
        mock_gps.on_location_update?(CLLocation(latitude: 37.7749, longitude: -122.4194))
        vm.pause_run()
        XCTAssertEqual(vm.state, .paused)
    }

    @MainActor
    func test_resume_from_paused_transitions_to_active() {
        let (vm, mock_gps) = make_vm_with_mock_gps()
        vm.start_run()
        mock_gps.on_location_update?(CLLocation(latitude: 37.7749, longitude: -122.4194))
        vm.pause_run()
        vm.resume_run()
        XCTAssertEqual(vm.state, .active)
    }

    @MainActor
    func test_end_run_transitions_to_ended() {
        let (vm, mock_gps) = make_vm_with_mock_gps()
        vm.start_run()
        mock_gps.on_location_update?(CLLocation(latitude: 37.7749, longitude: -122.4194))
        vm.end_run(context: container.mainContext)
        XCTAssertEqual(vm.state, .ended)
    }

    // MARK: - Metrics

    func test_avg_pace_calculation_accuracy() {
        // 1 mile in 600 seconds = 10:00/mile
        let pace = PaceCalculator.avgPace(distanceMiles: 1.0, durationSeconds: 600)
        XCTAssertEqual(pace, 600.0, accuracy: 0.1)
    }

    func test_avg_pace_for_3_1_miles_in_30_minutes() {
        // 5K (~3.1 miles) in 30:00 → ~9:41/mile (581 sec)
        let pace = PaceCalculator.avgPace(distanceMiles: 3.107, durationSeconds: 1800)
        XCTAssertEqual(pace, 579.5, accuracy: 1.0)
    }

    // MARK: - Post-run CompletedRun

    @MainActor
    func test_end_run_writes_completed_run_to_swiftdata() {
        let (vm, mock_gps) = make_vm_with_mock_gps()
        vm.start_run()
        mock_gps.on_location_update?(CLLocation(latitude: 37.7749, longitude: -122.4194))

        let context = container.mainContext
        vm.end_run(context: context)

        let descriptor = FetchDescriptor<CompletedRunModel>()
        let runs = (try? context.fetch(descriptor)) ?? []
        XCTAssertEqual(runs.count, 1, "Exactly one CompletedRunModel should be written")
        XCTAssertEqual(runs.first?.user_id, "test-user")
    }

    @MainActor
    func test_end_run_calls_healthkit_write() {
        let mock_hk = MockHealthKitAdapter()
        let (vm, mock_gps) = make_vm_with_mock_gps(healthkit: mock_hk)
        vm.start_run()
        mock_gps.on_location_update?(CLLocation(latitude: 37.7749, longitude: -122.4194))
        vm.end_run(context: container.mainContext)

        // HealthKit write is async — give it a moment
        let expectation = XCTestExpectation(description: "HealthKit write called")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            XCTAssertTrue(mock_hk.write_was_called)
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2)
    }

    // MARK: - Helpers

    @MainActor
    private func make_vm() -> RunTrackingViewModel {
        RunTrackingViewModel(
            user_id: "test-user",
            gps_service: MockGPSTrackingService(),
            healthkit_adapter: MockHealthKitAdapter(),
            sync_service: MockSyncService()
        )
    }

    @MainActor
    private func make_vm_with_mock_gps(
        healthkit: HealthKitAdapterProtocol = MockHealthKitAdapter()
    ) -> (RunTrackingViewModel, MockGPSTrackingService) {
        let gps = MockGPSTrackingService()
        let vm = RunTrackingViewModel(
            user_id: "test-user",
            gps_service: gps,
            healthkit_adapter: healthkit,
            sync_service: MockSyncService()
        )
        return (vm, gps)
    }
}

// MARK: - Minimal mock sync service for tests

final class MockSyncService: SupabaseSyncServiceProtocol {
    func sync_runner_profile(_ profile: RunnerProfileModel) async {}
    func sync_completed_run(_ run: CompletedRunModel) async {}
    func sync_coaching_preferences(_ prefs: CoachingPreferencesModel) async {}
    func sync_achievement(_ achievement: AchievementModel) async {}
    func process_offline_queue(context: ModelContext) async {}
}
