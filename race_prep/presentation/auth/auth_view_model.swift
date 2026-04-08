import Foundation
import Supabase
import GoogleSignIn
import UIKit

@MainActor
final class AuthViewModel: ObservableObject {
    @Published var session: Session?
    @Published var is_loading = true
    @Published var error: String?

    private let supabase = SupabaseClientProvider.shared.client

    init() {
        Task { await listen_to_auth_changes() }
    }

    // MARK: - Auth state listener

    func listen_to_auth_changes() async {
        for await (event, session) in supabase.auth.authStateChanges {
            self.session = session
            self.is_loading = false
            if event == .signedOut { self.session = nil }
        }
    }

    // MARK: - Email / password

    func sign_in_with_email(email: String, password: String) async {
        is_loading = true
        error = nil
        do {
            try await supabase.auth.signIn(email: email, password: password)
        } catch {
            self.error = error.localizedDescription
        }
        is_loading = false
    }

    func sign_up_with_email(email: String, password: String) async {
        is_loading = true
        error = nil
        do {
            try await supabase.auth.signUp(email: email, password: password)
        } catch {
            self.error = error.localizedDescription
        }
        is_loading = false
    }

    // MARK: - Google Sign-In
    // TRAP: openURL must be handled at the scene level in race_prep_app.swift,
    // not here or in AppDelegate.

    func sign_in_with_google() async {
        error = nil
        guard let window_scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root_vc = window_scene.windows.first?.rootViewController else {
            self.error = "Could not find root view controller"
            return
        }

        do {
            let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: root_vc)
            guard let id_token = result.user.idToken?.tokenString else {
                self.error = "Google Sign-In did not return an ID token"
                return
            }
            try await supabase.auth.signInWithIdToken(
                credentials: OpenIDConnectCredentials(provider: .google, idToken: id_token)
            )
        } catch {
            self.error = error.localizedDescription
        }
    }

    // MARK: - Sign out

    func sign_out() async {
        do {
            try await supabase.auth.signOut()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
