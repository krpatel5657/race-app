import UIKit
import Foundation

protocol HapticServiceProtocol {
    func trigger_for(_ cue: CoachingCue)
}

/// Wraps UIKit haptic generators. Maps each CoachingCue category to an appropriate
/// feedback pattern so users with headphones off still get a tactile alert.
final class HapticService: HapticServiceProtocol {

    private let notification_generator = UINotificationFeedbackGenerator()
    private let impact_medium = UIImpactFeedbackGenerator(style: .medium)
    private let impact_light = UIImpactFeedbackGenerator(style: .light)

    init() {
        notification_generator.prepare()
        impact_medium.prepare()
        impact_light.prepare()
    }

    func trigger_for(_ cue: CoachingCue) {
        switch cue {
        case .safety_critical:
            notification_generator.notificationOccurred(.error)

        case .pace_too_fast, .pace_too_slow:
            notification_generator.notificationOccurred(.warning)

        case .split_complete:
            notification_generator.notificationOccurred(.success)

        case .interval_transition:
            impact_medium.impactOccurred()

        case .distance_marker:
            impact_light.impactOccurred()

        case .heart_rate_zone_change(let zone):
            if zone == .zone5 {
                notification_generator.notificationOccurred(.warning)
            } else {
                impact_light.impactOccurred()
            }
        }
    }
}

// MARK: - Mock

final class MockHapticService: HapticServiceProtocol {
    var triggered_cues: [CoachingCue] = []
    func trigger_for(_ cue: CoachingCue) {
        triggered_cues.append(cue)
    }
}
