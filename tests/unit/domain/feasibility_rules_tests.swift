import XCTest

/// Tests for the deterministic feasibility labeling rules.
final class FeasibilityRulesTests: XCTestCase {

    // MARK: - Green label

    func test_green_label_for_achievable_5k_goal() {
        let result = FeasibilityRules.evaluate(
            race_type: "5k",
            current_5k_seconds: 1680,   // 28:00
            target_seconds: 1500,        // 25:00
            weeks_available: 16,
            weekly_mileage: 20,
            training_frequency: 4
        )
        XCTAssertEqual(result.label, "green")
    }

    // MARK: - Red label — insufficient weeks

    func test_red_label_for_marathon_with_10_weeks() {
        let result = FeasibilityRules.evaluate(
            race_type: "marathon",
            current_5k_seconds: nil,
            target_seconds: nil,
            weeks_available: 10,         // < 18 minimum
            weekly_mileage: 30,
            training_frequency: 4
        )
        XCTAssertEqual(result.label, "red")
        XCTAssertTrue(result.risk_factors.contains(where: { $0.contains("week") }),
                      "Risk factors should mention insufficient weeks")
    }

    func test_red_label_for_5k_with_6_weeks() {
        let result = FeasibilityRules.evaluate(
            race_type: "5k",
            current_5k_seconds: nil,
            target_seconds: nil,
            weeks_available: 6,          // < 8 minimum
            weekly_mileage: 15,
            training_frequency: 3
        )
        XCTAssertEqual(result.label, "red")
    }

    // MARK: - Red label — unrealistic pace target

    func test_red_label_for_35min_5k_targeting_sub20() {
        let result = FeasibilityRules.evaluate(
            race_type: "5k",
            current_5k_seconds: 2100,   // 35:00
            target_seconds: 1200,        // 20:00 — >40% faster
            weeks_available: 12,
            weekly_mileage: 15,
            training_frequency: 3
        )
        XCTAssertEqual(result.label, "red")
        XCTAssertNotNil(result.gap_seconds)
        XCTAssertLessThan(result.gap_seconds!, 0, "Gap should be negative when target is faster than predicted")
    }

    // MARK: - Yellow label — ambitious

    func test_yellow_label_for_moderately_ambitious_goal() {
        let result = FeasibilityRules.evaluate(
            race_type: "5k",
            current_5k_seconds: 1680,   // 28:00
            target_seconds: 1440,        // 24:00 — ~15% improvement
            weeks_available: 12,
            weekly_mileage: 20,
            training_frequency: 4
        )
        XCTAssertEqual(result.label, "yellow")
    }

    // MARK: - Alternatives

    func test_red_result_has_at_least_one_alternative() {
        let result = FeasibilityRules.evaluate(
            race_type: "marathon",
            current_5k_seconds: nil,
            target_seconds: nil,
            weeks_available: 8,
            weekly_mileage: 20,
            training_frequency: 3
        )
        XCTAssertEqual(result.label, "red")
        XCTAssertGreaterThanOrEqual(result.alternatives.count, 1,
                                    "Red result must include at least one alternative")
    }

    func test_green_result_has_no_alternatives() {
        let result = FeasibilityRules.evaluate(
            race_type: "5k",
            current_5k_seconds: 1680,
            target_seconds: 1560,
            weeks_available: 14,
            weekly_mileage: 20,
            training_frequency: 4
        )
        XCTAssertEqual(result.label, "green")
        XCTAssertTrue(result.alternatives.isEmpty)
    }
}

// MARK: - Pure Swift implementation mirroring edge function logic

struct FeasibilityResult {
    let label: String
    let risk_factors: [String]
    let alternatives: [String]
    let gap_seconds: Int?
}

enum FeasibilityRules {
    static let minimum_weeks = ["5k": 8, "10k": 10, "half_marathon": 14, "marathon": 18, "custom": 8]

    static func evaluate(
        race_type: String,
        current_5k_seconds: Int?,
        target_seconds: Int?,
        weeks_available: Int,
        weekly_mileage: Double,
        training_frequency: Int
    ) -> FeasibilityResult {
        var risk_factors: [String] = []
        var label: String = "green"
        var gap_seconds: Int? = nil
        var alternatives: [String] = []

        let weeks_min = minimum_weeks[race_type] ?? 8

        // Weeks check
        if weeks_available < weeks_min {
            label = "red"
            risk_factors.append("Only \(weeks_available) weeks available; \(weeks_min) recommended for a \(race_type).")
        }

        // VDOT gap check
        if let current = current_5k_seconds, let target = target_seconds {
            let vdot = VDOTCalculator.estimate(race_type: "5k", time_seconds: current)
            let predicted = VDOTCalculator.predict_finish_time(race_type: race_type, vdot: vdot)
            let gap = target - predicted
            gap_seconds = gap
            let gap_pct = Double(abs(gap)) / Double(target)

            if gap < 0 {
                if gap_pct > 0.20 {
                    label = "red"
                    risk_factors.append("Target is much faster than current predicted ability.")
                } else if gap_pct > 0.05 && label != "red" {
                    label = "yellow"
                    risk_factors.append("Target pace is ambitious relative to recent results.")
                }
            }
        }

        // Alternatives for red
        if label == "red" {
            alternatives.append("Extend timeline by 8 weeks")
            if target_seconds != nil {
                alternatives.append("More realistic finish time for current fitness")
            }
        }

        return FeasibilityResult(label: label, risk_factors: risk_factors, alternatives: alternatives, gap_seconds: gap_seconds)
    }
}
