import ActivityKit
import Foundation
import RacePrepShared

// MARK: - Activity attributes

struct RunActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var elapsed_seconds: Int
        var distance_miles: Double
        var current_pace_label: String   // e.g. "8:32"
        var is_paused: Bool
    }

    let user_id: String
}

// MARK: - Manager

/// Manages a single Live Activity for the active run.
/// Call start() when a run begins, update() on each GPS tick, end() on run end.
@MainActor
final class RunLiveActivityManager {

    private var activity: Activity<RunActivityAttributes>?

    func start(user_id: String) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        let attributes = RunActivityAttributes(user_id: user_id)
        let initial_state = RunActivityAttributes.ContentState(
            elapsed_seconds: 0,
            distance_miles: 0,
            current_pace_label: "--:--",
            is_paused: false
        )
        let content = ActivityContent(state: initial_state, staleDate: nil)

        activity = try? Activity.request(
            attributes: attributes,
            content: content,
            pushType: nil
        )
    }

    func update(elapsed_seconds: Int, distance_miles: Double, pace_secs_per_mile: Double, is_paused: Bool) {
        guard let activity else { return }
        let state = RunActivityAttributes.ContentState(
            elapsed_seconds: elapsed_seconds,
            distance_miles: distance_miles,
            current_pace_label: PaceCalculator.formatPace(secondsPerMile: pace_secs_per_mile),
            is_paused: is_paused
        )
        let content = ActivityContent(state: state, staleDate: nil)
        Task { await activity.update(content) }
    }

    func end(elapsed_seconds: Int, distance_miles: Double) {
        guard let activity else { return }
        let final_state = RunActivityAttributes.ContentState(
            elapsed_seconds: elapsed_seconds,
            distance_miles: distance_miles,
            current_pace_label: "--:--",
            is_paused: false
        )
        let content = ActivityContent(state: final_state, staleDate: nil)
        Task {
            await activity.end(content, dismissalPolicy: .after(Date().addingTimeInterval(30)))
        }
        self.activity = nil
    }
}
