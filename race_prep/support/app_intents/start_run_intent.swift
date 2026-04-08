import AppIntents
import Foundation

/// "Hey Siri, start my run with Race Prep"
struct StartRunIntent: AppIntent {
    static var title: LocalizedStringResource = "Start a Run"
    static var description = IntentDescription("Start tracking a run in Race Prep.")
    static var openAppWhenRun = true   // Run tracking requires the app to be foreground

    func perform() async throws -> some IntentResult {
        // Deep link into the run tracking flow via URL scheme
        // The app's scene delegate handles raceprep://start-run
        await UIApplication.shared.open(URL(string: "raceprep://start-run")!)
        return .result()
    }
}

/// Donate the intent after each run starts so Siri learns the pattern.
enum AppIntentDonator {
    static func donate_run_started() {
        let intent = StartRunIntent()
        let interaction = INInteraction(intent: INSendMessageIntent(), response: nil)
        // AppIntents donation via shortcut
        Task {
            try? await AppShortcuts.updateAppShortcutParameters()
        }
    }
}

/// Required for App Shortcuts (Siri integration).
struct RacePrepShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartRunIntent(),
            phrases: [
                "Start a run with \(.applicationName)",
                "Begin tracking with \(.applicationName)",
            ],
            shortTitle: "Start Run",
            systemImageName: "figure.run"
        )
    }
}
