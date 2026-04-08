import SwiftUI
import SwiftData

struct CoachingPreferencesView: View {
    @StateObject private var vm: CoachingPreferencesViewModel
    @Environment(\.dismiss) private var dismiss

    init(preferences: CoachingPreferencesModel, context: ModelContext) {
        _vm = StateObject(wrappedValue: CoachingPreferencesViewModel(
            preferences: preferences,
            context: context
        ))
    }

    var body: some View {
        NavigationStack {
            Form {
                nlp_section
                pace_alerts_section
                cue_style_section
                advanced_section
            }
            .navigationTitle("Coaching Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        vm.save_preferences()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .sheet(isPresented: $vm.show_diff_confirmation) {
                if let patch = vm.pending_patch {
                    PreferenceDiffView(patch: patch, on_confirm: vm.confirm_patch, on_discard: vm.discard_patch)
                }
            }
            .alert("Error", isPresented: .constant(vm.error_message != nil)) {
                Button("OK") { vm.error_message = nil }
            } message: {
                Text(vm.error_message ?? "")
            }
        }
    }

    // MARK: - Sections

    private var nlp_section: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text("Tell me how you'd like to be coached")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                TextField(
                    "e.g. "Only tell me when I'm going too slow"",
                    text: $vm.nlp_input,
                    axis: .vertical
                )
                .lineLimit(3...6)
                .textFieldStyle(.plain)

                Button(action: vm.submit_nlp_input) {
                    if vm.is_loading {
                        ProgressView().frame(maxWidth: .infinity)
                    } else {
                        Text("Apply with AI").frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(vm.nlp_input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || vm.is_loading)
            }
            .padding(.vertical, 4)
        } header: {
            Text("Natural Language")
        } footer: {
            Text("Describe your preferences in plain English — the AI will suggest changes for you to confirm.")
        }
    }

    private var pace_alerts_section: some View {
        Section("Pace Alerts") {
            Toggle("Alert when too fast", isOn: $vm.preferences.alert_too_fast)
            Toggle("Alert when too slow", isOn: $vm.preferences.alert_too_slow)
            Toggle("Mile split announcements", isOn: $vm.preferences.alert_splits)
            Toggle("Distance markers (every 0.5 mi)", isOn: $vm.preferences.alert_distance_markers)
            Toggle("Heart rate zone changes", isOn: $vm.preferences.alert_hr_zones)
        }
    }

    private var cue_style_section: some View {
        Section("Cue Delivery") {
            Picker("Type", selection: $vm.preferences.cue_type) {
                Text("Voice").tag("voice")
                Text("Haptic only").tag("haptic")
                Text("None").tag("none")
            }
            Picker("Coaching style", selection: $vm.preferences.coaching_style) {
                Text("Supportive").tag("supportive")
                Text("Drill sergeant").tag("drill_sergeant")
                Text("Minimal").tag("minimal")
            }
        }
    }

    private var advanced_section: some View {
        Section("Advanced") {
            Stepper(
                "Minimum interval: \(vm.preferences.minimum_cue_interval_seconds)s",
                value: $vm.preferences.minimum_cue_interval_seconds,
                in: 10...120,
                step: 5
            )
            HStack {
                Text("Too-fast threshold")
                Spacer()
                Text("\(Int(vm.preferences.pace_too_fast_threshold_secs))s")
                    .foregroundStyle(.secondary)
            }
            Slider(value: $vm.preferences.pace_too_fast_threshold_secs, in: 5...30, step: 1)

            HStack {
                Text("Too-slow threshold")
                Spacer()
                Text("\(Int(vm.preferences.pace_too_slow_threshold_secs))s")
                    .foregroundStyle(.secondary)
            }
            Slider(value: $vm.preferences.pace_too_slow_threshold_secs, in: 5...30, step: 1)
        }
    }
}

// MARK: - Diff confirmation sheet

struct PreferenceDiffView: View {
    let patch: PreferencePatchDTO
    let on_confirm: () -> Void
    let on_discard: () -> Void

    var body: some View {
        NavigationStack {
            List {
                Section("Proposed changes") {
                    let changes = patch.diff_description
                    if changes.isEmpty {
                        Text("No changes detected.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(changes, id: \.self) { line in
                            Label(line, systemImage: "arrow.right.circle")
                                .font(.subheadline)
                        }
                    }
                }
            }
            .navigationTitle("Review Changes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") { on_confirm() }
                        .disabled(patch.diff_description.isEmpty)
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Discard") { on_discard() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
