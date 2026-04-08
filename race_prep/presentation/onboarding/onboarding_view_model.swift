import Foundation
import SwiftData
import HealthKit
import CoreLocation
import UserNotifications

enum OnboardingStep {
    case welcome
    case permissions
    case profile
}

@MainActor
final class OnboardingViewModel: ObservableObject {
    @Published var step: OnboardingStep = .welcome
    @Published var is_loading = false
    @Published var error: String?

    // Profile form state
    @Published var age_range = "25-34"
    @Published var gender: String? = nil
    @Published var experience_level = "beginner"
    @Published var weekly_mileage: Double = 15
    @Published var training_frequency = 3
    @Published var available_days: Set<String> = ["monday", "wednesday", "saturday"]
    @Published var injury_history = ""
    @Published var coaching_style = "supportive"

    // Permission results
    @Published var healthkit_authorized = false
    @Published var location_authorized = false

    private let health_store = HKHealthStore()
    private let location_manager = CLLocationManager()
    private let sync_service: SupabaseSyncServiceProtocol

    init(sync_service: SupabaseSyncServiceProtocol = SupabaseSyncService()) {
        self.sync_service = sync_service
    }

    // MARK: - Navigation

    func advance_to_permissions() { step = .permissions }
    func advance_to_profile() { step = .profile }

    // MARK: - Permission requests

    func request_healthkit() async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let read_types: Set<HKObjectType> = [
            HKObjectType.workoutType(),
            HKObjectType.quantityType(forIdentifier: .heartRate)!,
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!,
            HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning)!,
        ]
        let write_types: Set<HKSampleType> = [
            HKObjectType.workoutType(),
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!,
            HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning)!,
        ]
        // TRAP: result may be denied — that is acceptable, do not block
        do {
            try await health_store.requestAuthorization(toShare: write_types, read: read_types)
            healthkit_authorized = health_store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized
        } catch {
            healthkit_authorized = false // graceful degradation
        }
    }

    func request_location() {
        location_manager.requestWhenInUseAuthorization()
        location_authorized = true // actual result comes via delegate; optimistic here
    }

    func request_notifications() async {
        _ = try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .badge, .sound])
    }

    // MARK: - Profile submission

    func submit_profile(context: ModelContext, user_id: String) async {
        guard validate_profile() else { return }
        is_loading = true

        let profile = RunnerProfileModel(
            user_id: user_id,
            age_range: age_range,
            experience_level: experience_level,
            weekly_mileage: weekly_mileage,
            training_frequency: training_frequency,
            available_days: Array(available_days).sorted(),
            coaching_style: coaching_style,
            gender: gender.flatMap { $0.isEmpty ? nil : $0 },
            injury_history: injury_history.isEmpty ? nil : injury_history
        )
        profile.healthkit_authorized = healthkit_authorized
        profile.onboarding_completed = true

        context.insert(profile)

        // Default preferences
        let coaching_prefs = CoachingPreferencesModel(user_id: user_id)
        let plan_prefs = PlanPreferencesModel(user_id: user_id)
        let notif_prefs = NotificationPreferencesModel(user_id: user_id)
        context.insert(coaching_prefs)
        context.insert(plan_prefs)
        context.insert(notif_prefs)

        try? context.save()

        await sync_service.sync_runner_profile(profile)
        is_loading = false
    }

    private func validate_profile() -> Bool {
        guard !age_range.isEmpty,
              !experience_level.isEmpty,
              training_frequency >= 1 && training_frequency <= 7
        else {
            error = "Please complete all required fields."
            return false
        }
        return true
    }
}
