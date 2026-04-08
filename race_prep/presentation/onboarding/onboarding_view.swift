import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var auth_vm: AuthViewModel
    @Environment(\.modelContext) var context
    @StateObject private var vm = OnboardingViewModel()

    var body: some View {
        switch vm.step {
        case .welcome:      WelcomeView(vm: vm)
        case .permissions:  PermissionsView(vm: vm)
        case .profile:      ProfileSetupView(vm: vm, on_submit: submit)
        }
    }

    private func submit() {
        guard let user_id = auth_vm.session?.user.id.uuidString else { return }
        Task { await vm.submit_profile(context: context, user_id: user_id) }
    }
}

// MARK: - Welcome

struct WelcomeView: View {
    @ObservedObject var vm: OnboardingViewModel

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "figure.run.circle.fill")
                .resizable().frame(width: 80, height: 80).foregroundStyle(.accent)
            Text("Welcome to Race Prep").font(.largeTitle.bold())
            Text("Your honest, adaptive running coach.\nWe'll build a plan that fits your real fitness — not an idealized version of it.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
            Spacer()
            Button("Get Started") { vm.advance_to_permissions() }
                .buttonStyle(.borderedProminent)
                .padding(.horizontal, 32)
                .padding(.bottom, 48)
        }
    }
}

// MARK: - Permissions

struct PermissionsView: View {
    @ObservedObject var vm: OnboardingViewModel

    var body: some View {
        VStack(spacing: 0) {
            Text("A few permissions").font(.title.bold()).padding(.top, 48)
            Text("Race Prep works best with access to your health data and location. You can change these in Settings at any time.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding()

            VStack(spacing: 16) {
                permission_row(
                    icon: "heart.fill", color: .red,
                    title: "Health Data",
                    description: "Tracks calories, heart rate, and workout history"
                )
                permission_row(
                    icon: "location.fill", color: .blue,
                    title: "Location",
                    description: "Records your GPS route during runs"
                )
                permission_row(
                    icon: "bell.fill", color: .orange,
                    title: "Notifications",
                    description: "Reminders before workouts and weekly recaps"
                )
            }
            .padding()

            Spacer()

            Button("Continue") {
                Task {
                    await vm.request_healthkit()
                    vm.request_location()
                    await vm.request_notifications()
                    vm.advance_to_profile()
                }
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal, 32)
            .padding(.bottom, 48)
        }
    }

    private func permission_row(icon: String, color: Color, title: String, description: String) -> some View {
        HStack(spacing: 16) {
            Image(systemName: icon).foregroundStyle(color).frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold))
                Text(description).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Profile Setup

struct ProfileSetupView: View {
    @ObservedObject var vm: OnboardingViewModel
    let on_submit: () -> Void

    private let age_ranges = ["Under 18", "18-24", "25-34", "35-44", "45-54", "55-64", "65+"]
    private let experience_levels = ["beginner", "intermediate", "advanced"]
    private let coaching_styles = ["minimal", "supportive", "performance"]
    private let all_days = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]

    var body: some View {
        NavigationStack {
            Form {
                Section("About You") {
                    Picker("Age Range", selection: $vm.age_range) {
                        ForEach(age_ranges, id: \.self) { Text($0).tag($0) }
                    }
                    Picker("Experience Level", selection: $vm.experience_level) {
                        Text("Beginner").tag("beginner")
                        Text("Intermediate").tag("intermediate")
                        Text("Advanced").tag("advanced")
                    }
                    .pickerStyle(.segmented)
                }

                Section("Your Training") {
                    HStack {
                        Text("Current weekly mileage")
                        Spacer()
                        Text("\(Int(vm.weekly_mileage)) mi")
                    }
                    Slider(value: $vm.weekly_mileage, in: 0...80, step: 1)
                    Stepper("Days per week: \(vm.training_frequency)",
                            value: $vm.training_frequency, in: 1...7)
                }

                Section("Available Days") {
                    ForEach(all_days, id: \.self) { day in
                        Toggle(day.capitalized, isOn: Binding(
                            get: { vm.available_days.contains(day) },
                            set: { if $0 { vm.available_days.insert(day) } else { vm.available_days.remove(day) } }
                        ))
                    }
                }

                Section("Coaching Style") {
                    Picker("Style", selection: $vm.coaching_style) {
                        Text("Minimal").tag("minimal")
                        Text("Supportive").tag("supportive")
                        Text("Performance").tag("performance")
                    }
                    .pickerStyle(.segmented)
                }

                Section("Injury History (optional)") {
                    TextField("Any injuries or constraints?", text: $vm.injury_history, axis: .vertical)
                        .lineLimit(3)
                }
            }
            .navigationTitle("Your Profile")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Continue", action: on_submit)
                        .disabled(vm.is_loading)
                }
            }
            .overlay {
                if vm.is_loading { ProgressView() }
            }
        }
    }
}
