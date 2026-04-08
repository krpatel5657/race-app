import WidgetKit
import Foundation

/// Writes today's workout data to the shared App Group UserDefaults
/// so the widget can read it without a shared ModelContainer.
/// Call after every plan refresh and run completion.
enum WidgetDataWriter {

    private static let suite_name = "group.com.raceprep"

    static func write_today_workout(_ workout: WorkoutModel?) {
        guard let defaults = UserDefaults(suiteName: suite_name) else { return }
        if let workout {
            defaults.set(workout.workout_type, forKey: "today_workout_type")
            defaults.set(workout.planned_distance_miles, forKey: "today_workout_distance")
            defaults.set(workout.instructions, forKey: "today_workout_instructions")
            defaults.set(workout.is_completed, forKey: "today_workout_completed")
        } else {
            defaults.removeObject(forKey: "today_workout_type")
            defaults.removeObject(forKey: "today_workout_distance")
            defaults.removeObject(forKey: "today_workout_instructions")
            defaults.removeObject(forKey: "today_workout_completed")
        }
        WidgetCenter.shared.reloadTimelines(ofKind: "TodayWorkoutWidget")
    }
}
