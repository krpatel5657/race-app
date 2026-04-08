import Foundation

/// Reads build-time configuration values from Info.plist.
/// Values are injected via .xcconfig files — never hardcoded.
enum AppConfig {
    static let supabase_url = URL(string: Bundle.main.object(forInfoDictionaryKey: "SupabaseURL") as! String)!
    static let supabase_anon_key = Bundle.main.object(forInfoDictionaryKey: "SupabaseAnonKey") as! String
    static let google_client_id = Bundle.main.object(forInfoDictionaryKey: "GoogleClientID") as! String
    static let sentry_dsn = Bundle.main.object(forInfoDictionaryKey: "SentryDSN") as! String
    static let posthog_api_key = Bundle.main.object(forInfoDictionaryKey: "PostHogAPIKey") as! String
    static let posthog_host = Bundle.main.object(forInfoDictionaryKey: "PostHogHost") as! String
}
