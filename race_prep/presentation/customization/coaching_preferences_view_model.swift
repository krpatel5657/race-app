import Foundation
import SwiftData

@MainActor
final class CoachingPreferencesViewModel: ObservableObject {

    @Published var preferences: CoachingPreferencesModel
    @Published var nlp_input: String = ""
    @Published var pending_patch: PreferencePatchDTO? = nil
    @Published var is_loading = false
    @Published var error_message: String? = nil
    @Published var show_diff_confirmation = false

    private let nlp_client: NLPParserClientProtocol
    private let sync_service: SupabaseSyncServiceProtocol
    private let context: ModelContext

    init(
        preferences: CoachingPreferencesModel,
        context: ModelContext,
        nlp_client: NLPParserClientProtocol = NLPParserClient(),
        sync_service: SupabaseSyncServiceProtocol = SupabaseSyncService()
    ) {
        self.preferences = preferences
        self.context = context
        self.nlp_client = nlp_client
        self.sync_service = sync_service
    }

    // MARK: - NLP flow

    func submit_nlp_input() {
        let text = nlp_input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        is_loading = true
        error_message = nil

        Task {
            do {
                let patch = try await nlp_client.parse(text: text, current_preferences: preferences)
                pending_patch = patch
                show_diff_confirmation = true
            } catch {
                error_message = error.localizedDescription
            }
            is_loading = false
        }
    }

    func confirm_patch() {
        guard let patch = pending_patch else { return }
        patch.apply(to: preferences)
        pending_patch = nil
        show_diff_confirmation = false
        nlp_input = ""
        save_and_sync()
    }

    func discard_patch() {
        pending_patch = nil
        show_diff_confirmation = false
    }

    // MARK: - Direct settings save

    func save_preferences() {
        save_and_sync()
    }

    private func save_and_sync() {
        try? context.save()
        Task { await sync_service.sync_coaching_preferences(preferences) }
    }
}
