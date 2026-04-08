import SwiftUI
import Charts
import SwiftData
import RacePrepShared

struct StatsView: View {
    @StateObject private var vm: StatsViewModel
    @Environment(\.modelContext) private var context

    init(context: ModelContext) {
        _vm = StateObject(wrappedValue: StatsViewModel(context: context))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if vm.is_loading {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 200)
                } else {
                    VStack(spacing: 24) {
                        summary_cards
                        weekly_mileage_chart
                        pace_trend_chart
                        personal_records_list
                    }
                    .padding()
                }
            }
            .navigationTitle("Your Stats")
            .onAppear { vm.load() }
        }
    }

    // MARK: - Summary cards

    private var summary_cards: some View {
        HStack(spacing: 12) {
            stat_card(title: "Streak", value: "\(vm.current_streak)", unit: "days", color: .orange)
            stat_card(
                title: "Completion",
                value: String(format: "%.0f%%", vm.completion_rate * 100),
                unit: "of plan",
                color: .green
            )
        }
    }

    private func stat_card(title: String, value: String, unit: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundStyle(color)
            Text(unit)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Weekly mileage chart

    private var weekly_mileage_chart: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Weekly Mileage")
                .font(.headline)
            Chart(vm.weekly_mileage) { point in
                BarMark(
                    x: .value("Week", point.week_start, unit: .weekOfYear),
                    y: .value("Miles", point.miles)
                )
                .foregroundStyle(.blue.gradient)
                .cornerRadius(4)
            }
            .frame(height: 160)
            .chartXAxis {
                AxisMarks(values: .stride(by: .weekOfYear, count: 3)) { value in
                    if let date = value.as(Date.self) {
                        AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                    }
                }
            }
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Pace trend chart

    private var pace_trend_chart: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Pace Trend")
                .font(.headline)
            Text("Lower is faster")
                .font(.caption)
                .foregroundStyle(.secondary)
            Chart(vm.pace_trend) { point in
                LineMark(
                    x: .value("Date", point.date),
                    y: .value("Pace", point.pace_secs_per_mile)
                )
                .foregroundStyle(.green)
                PointMark(
                    x: .value("Date", point.date),
                    y: .value("Pace", point.pace_secs_per_mile)
                )
                .foregroundStyle(.green)
            }
            .frame(height: 160)
            .chartYAxis {
                AxisMarks { value in
                    if let secs = value.as(Double.self) {
                        AxisValueLabel {
                            Text(PaceCalculator.formatPace(secondsPerMile: secs))
                                .font(.caption2)
                        }
                    }
                }
            }
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Personal records

    private var personal_records_list: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Personal Records")
                .font(.headline)
            if vm.personal_records.isEmpty {
                Text("Complete runs to see your personal records.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(vm.personal_records) { pr in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(pr.distance_label)
                                .font(.subheadline.weight(.semibold))
                            Text(pr.date, style: .date)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(PaceCalculator.formatPace(secondsPerMile: pr.pace_secs_per_mile) + "/mi")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.primary)
                    }
                    .padding(.vertical, 4)
                    Divider()
                }
            }
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
}
