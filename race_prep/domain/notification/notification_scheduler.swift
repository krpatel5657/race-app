import UserNotifications
import Foundation
import SwiftData

protocol NotificationSchedulerProtocol {
    func schedule_pre_run_reminder(for workout: WorkoutModel, preferences: NotificationPreferencesModel) async
    func cancel_reminders_for(workout_id: String) async
    func schedule_weekly_recap_trigger() async
    func request_authorization() async -> Bool
}

final class NotificationScheduler: NotificationSchedulerProtocol {

    private let center = UNUserNotificationCenter.current()

    func request_authorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    // MARK: - Pre-run reminders

    func schedule_pre_run_reminder(for workout: WorkoutModel, preferences: NotificationPreferencesModel) async {
        guard preferences.pre_run_reminders_enabled else { return }

        let minutes_before = preferences.reminder_minutes_before
        let trigger_date = workout.scheduled_date.addingTimeInterval(-TimeInterval(minutes_before * 60))
        guard trigger_date > Date() else { return }

        let content = UNMutableNotificationContent()
        content.title = "Time to run!"
        content.body = "\(workout.workout_type.capitalized) · \(workout.instructions ?? "Today's scheduled workout")"
        content.sound = .default

        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: trigger_date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let request = UNNotificationRequest(
            identifier: "pre_run_\(workout.id)",
            content: content,
            trigger: trigger
        )
        try? await center.add(request)
    }

    func cancel_reminders_for(workout_id: String) async {
        center.removePendingNotificationRequests(withIdentifiers: ["pre_run_\(workout_id)"])
    }

    // MARK: - Weekly recap push trigger

    /// Schedules a local fallback weekly recap notification for Monday morning.
    /// The real recap is delivered via push with content-available:1 from the Edge Function.
    func schedule_weekly_recap_trigger() async {
        let content = UNMutableNotificationContent()
        content.title = "Your weekly recap is ready"
        content.body = "See how your training went this week."
        content.sound = .default

        var comps = DateComponents()
        comps.weekday = 2  // Monday
        comps.hour = 8
        comps.minute = 0
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let request = UNNotificationRequest(
            identifier: "weekly_recap_local",
            content: content,
            trigger: trigger
        )
        try? await center.add(request)
    }
}

// MARK: - Mock

final class MockNotificationScheduler: NotificationSchedulerProtocol {
    var scheduled_workouts: [WorkoutModel] = []
    var cancelled_ids: [String] = []
    var recap_scheduled = false
    var authorization_result = true

    func request_authorization() async -> Bool { authorization_result }

    func schedule_pre_run_reminder(for workout: WorkoutModel, preferences: NotificationPreferencesModel) async {
        scheduled_workouts.append(workout)
    }

    func cancel_reminders_for(workout_id: String) async {
        cancelled_ids.append(workout_id)
    }

    func schedule_weekly_recap_trigger() async {
        recap_scheduled = true
    }
}
