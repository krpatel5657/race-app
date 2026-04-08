import SwiftUI
import SwiftData

struct RootView: View {
    @EnvironmentObject var auth_vm: AuthViewModel
    @Query private var profiles: [RunnerProfileModel]

    var body: some View {
        Group {
            if auth_vm.is_loading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if auth_vm.session == nil {
                AuthView()
            } else if needs_onboarding {
                OnboardingView()
            } else {
                MainTabView()
            }
        }
        .animation(.easeInOut(duration: 0.25), value: auth_vm.session?.user.id)
    }

    private var needs_onboarding: Bool {
        guard let user_id = auth_vm.session?.user.id.uuidString else { return true }
        let profile = profiles.first(where: { $0.user_id == user_id })
        return profile == nil || !profile!.onboarding_completed
    }
}
