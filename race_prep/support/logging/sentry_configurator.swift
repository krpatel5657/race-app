import Foundation
import Sentry

/// Sets up Sentry crash reporting. Call once in AppDelegate/App init.
/// Rules:
/// - sendDefaultPii = false (no email, name, or device fingerprint sent)
/// - No GPS coordinates in breadcrumbs — only state transitions
enum SentryConfigurator {

    static func configure() {
        SentrySDK.start { options in
            options.dsn = AppConfig.sentry_dsn
            options.sendDefaultPii = false
            options.debug = false
            options.tracesSampleRate = 0.1   // 10% of sessions traced
            options.profilesSampleRate = 0.1
            options.attachScreenshot = false // never capture screen (may show PII)
        }
    }

    /// Add a breadcrumb for major state transitions.
    /// Never include GPS coordinates, HR data, or user content.
    static func breadcrumb(category: String, message: String, level: SentryLevel = .info) {
        let crumb = Breadcrumb()
        crumb.category = category
        crumb.message = message
        crumb.level = level
        SentrySDK.addBreadcrumb(crumb)
    }
}
