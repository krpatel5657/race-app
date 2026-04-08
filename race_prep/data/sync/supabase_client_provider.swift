import Foundation
import Supabase

/// Singleton Supabase client. Initialized once at app start.
/// All services must use this shared instance — never create a new SupabaseClient elsewhere.
final class SupabaseClientProvider {
    static let shared = SupabaseClientProvider()

    let client: SupabaseClient

    private init() {
        client = SupabaseClient(
            supabaseURL: AppConfig.supabase_url,
            supabaseKey: AppConfig.supabase_anon_key
        )
    }
}
