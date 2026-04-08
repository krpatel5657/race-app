import SwiftUI
import RacePrepShared

struct ActiveRunView: View {
    @ObservedObject var vm: RunTrackingViewModel
    @Environment(\.modelContext) var context
    @State private var show_end_confirmation = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                // Status indicator
                status_bar

                Spacer()

                // Primary metrics — large, glanceable
                VStack(spacing: 32) {
                    metric_block(
                        label: "DISTANCE",
                        value: String(format: "%.2f", vm.distance_miles),
                        unit: "mi"
                    )
                    HStack(spacing: 48) {
                        metric_block(
                            label: "AVG PACE",
                            value: PaceCalculator.formatPace(secondsPerMile: vm.avg_pace_secs_per_mile),
                            unit: ""
                        )
                        metric_block(
                            label: "TIME",
                            value: PaceCalculator.formatDuration(seconds: vm.elapsed_seconds),
                            unit: ""
                        )
                    }
                    if vm.current_pace_secs_per_mile > 0 {
                        metric_block(
                            label: "CURRENT PACE",
                            value: PaceCalculator.formatPace(secondsPerMile: vm.current_pace_secs_per_mile),
                            unit: ""
                        )
                        .foregroundStyle(pace_color)
                    }
                }

                Spacer()

                // Controls
                control_buttons
                    .padding(.bottom, 48)
            }
        }
        .alert("End this run?", isPresented: $show_end_confirmation) {
            Button("End Run", role: .destructive) { vm.end_run(context: context) }
            Button("Cancel", role: .cancel) {}
        }
        .statusBarHidden()
    }

    // MARK: - Subviews

    private var status_bar: some View {
        HStack {
            Circle()
                .fill(state_color)
                .frame(width: 10, height: 10)
            Text(state_label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.7))
            Spacer()
            if vm.split_count > 0 {
                Text("Mile \(vm.split_count)")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.5))
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 16)
    }

    private var control_buttons: some View {
        HStack(spacing: 40) {
            switch vm.state {
            case .waiting_for_gps:
                ProgressView().tint(.white)
            case .active:
                run_button(label: "PAUSE", icon: "pause.fill") { vm.pause_run() }
                run_button(label: "END", icon: "stop.fill", color: .red) {
                    show_end_confirmation = true
                }
            case .paused:
                run_button(label: "RESUME", icon: "play.fill") { vm.resume_run() }
                run_button(label: "END", icon: "stop.fill", color: .red) {
                    show_end_confirmation = true
                }
            default:
                EmptyView()
            }
        }
    }

    private func metric_block(label: String, value: String, unit: String) -> some View {
        VStack(spacing: 4) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.5))
                .kerning(1.5)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.system(size: 52, weight: .bold, design: .rounded))
                if !unit.isEmpty {
                    Text(unit).font(.title3).foregroundStyle(.white.opacity(0.6))
                }
            }
            .foregroundStyle(.white)
        }
    }

    private func run_button(label: String, icon: String, color: Color = .white, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.title)
                Text(label).font(.caption.weight(.bold)).kerning(1)
            }
            .foregroundStyle(color)
        }
    }

    // MARK: - State-derived values

    private var state_label: String {
        switch vm.state {
        case .waiting_for_gps: return "Waiting for GPS…"
        case .active:          return "Recording"
        case .paused:          return "Paused"
        default:               return ""
        }
    }

    private var state_color: Color {
        switch vm.state {
        case .active: return .green
        case .paused: return .orange
        default:      return .gray
        }
    }

    private var pace_color: Color {
        guard let target = vm.planned_workout?.planned_pace_min_secs.map(Double.init) else { return .white }
        let diff = vm.current_pace_secs_per_mile - target
        if diff > 15 { return .orange }     // too slow
        if diff < -10 { return .yellow }    // too fast
        return .green                        // on pace
    }
}
