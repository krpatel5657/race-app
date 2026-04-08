import WidgetKit
import SwiftUI
import SwiftData
import RacePrepShared

// MARK: - Entry

struct TodayWorkoutEntry: TimelineEntry {
    let date: Date
    let workout: WorkoutSnapshot?
}

struct WorkoutSnapshot {
    let workout_type: String
    let planned_distance_miles: Double?
    let instructions: String?
    let is_completed: Bool
}

// MARK: - Provider

struct TodayWorkoutProvider: TimelineProvider {

    func placeholder(in context: Context) -> TodayWorkoutEntry {
        TodayWorkoutEntry(date: Date(), workout: WorkoutSnapshot(
            workout_type: "easy",
            planned_distance_miles: 5.0,
            instructions: "Easy effort run",
            is_completed: false
        ))
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayWorkoutEntry) -> Void) {
        completion(placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayWorkoutEntry>) -> Void) {
        let entry = TodayWorkoutEntry(date: Date(), workout: load_today_workout())
        // Refresh at midnight so tomorrow's workout appears
        let midnight = Calendar.current.startOfDay(for: Date().addingTimeInterval(86400))
        let timeline = Timeline(entries: [entry], policy: .after(midnight))
        completion(timeline)
    }

    private func load_today_workout() -> WorkoutSnapshot? {
        // Widgets cannot share a ModelContainer with the app; read from UserDefaults app group
        // The main app writes today's workout to UserDefaults(suiteName: "group.com.raceprep")
        // on every plan refresh and run completion.
        guard let suite = UserDefaults(suiteName: "group.com.raceprep"),
              let type = suite.string(forKey: "today_workout_type")
        else { return nil }

        return WorkoutSnapshot(
            workout_type: type,
            planned_distance_miles: suite.object(forKey: "today_workout_distance") as? Double,
            instructions: suite.string(forKey: "today_workout_instructions"),
            is_completed: suite.bool(forKey: "today_workout_completed")
        )
    }
}

// MARK: - View

struct TodayWorkoutWidgetView: View {
    let entry: TodayWorkoutEntry

    var body: some View {
        if let workout = entry.workout {
            VStack(alignment: .leading, spacing: 6) {
                Label(workout.workout_type.capitalized, systemImage: workout_icon(workout.workout_type))
                    .font(.headline)
                    .foregroundStyle(workout.is_completed ? .secondary : .primary)

                if let dist = workout.planned_distance_miles {
                    Text(String(format: "%.1f mi", dist))
                        .font(.title2.bold())
                        .foregroundStyle(workout.is_completed ? .secondary : .accentColor)
                }

                if let instructions = workout.instructions {
                    Text(instructions)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                if workout.is_completed {
                    Label("Completed", systemImage: "checkmark.circle.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.green)
                }
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            VStack {
                Image(systemName: "figure.run")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
                Text("No workout today")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func workout_icon(_ type: String) -> String {
        switch type {
        case "easy":      return "figure.walk"
        case "tempo":     return "figure.run"
        case "intervals": return "bolt.fill"
        case "long":      return "road.lanes"
        case "rest":      return "moon.zzz"
        default:          return "figure.run"
        }
    }
}

// MARK: - Widget definition

struct TodayWorkoutWidget: Widget {
    let kind = "TodayWorkoutWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TodayWorkoutProvider()) { entry in
            TodayWorkoutWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Today's Workout")
        .description("See your planned workout for today at a glance.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
