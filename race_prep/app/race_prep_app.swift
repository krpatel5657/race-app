import SwiftUI
import SwiftData
import GoogleSignIn
import Sentry

@main
struct RacePrepApp: App {

    // MARK: - ModelContainer (created once, passed via environment)

    let container: ModelContainer = {
        let schema = Schema(RacePrepSchemaV1.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(
                for: schema,
                migrationPlan: RacePrepMigrationPlan.self,
                configurations: [config]
            )
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }()

    // MARK: - Shared services

    @StateObject private var auth_vm = AuthViewModel()

    // MARK: - Init

    init() {
        configure_sentry()
        configure_google_sign_in()
    }

    // MARK: - Scene

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(auth_vm)
                .modelContainer(container)
                .onOpenURL { url in
                    // TRAP: must be here (scene level), not in AppDelegate
                    GIDSignIn.sharedInstance.handle(url)
                }
        }
    }

    // MARK: - Private configuration

    private func configure_sentry() {
        SentrySDK.start { options in
            options.dsn = AppConfig.sentry_dsn
            options.sendDefaultPii = false   // never send PII
            options.tracesSampleRate = 0.2
            #if DEBUG
            options.environment = "development"
            #else
            options.environment = "production"
            #endif
        }
    }

    private func configure_google_sign_in() {
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(
            clientID: AppConfig.google_client_id
        )
    }
}
