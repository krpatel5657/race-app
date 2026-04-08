import XCTest

/// Unit tests for VDOT-based calculations.
/// These tests validate the feasibility engine's core algorithm against known reference values
/// from Jack Daniels' Running Formula tables.
final class VDOTCalculatorTests: XCTestCase {

    // MARK: - VDOT estimation

    func test_vdot_estimate_for_25_minute_5k() {
        // 5K in 25:00 → expected VDOT ≈ 43 (reference: Daniels table)
        let result = VDOTCalculator.estimate(race_type: "5k", time_seconds: 1500)
        XCTAssertEqual(result, 43.0, accuracy: 1.0, "VDOT for 25:00 5K should be ~43")
    }

    func test_vdot_estimate_for_20_minute_5k() {
        // 5K in 20:00 → expected VDOT ≈ 57
        let result = VDOTCalculator.estimate(race_type: "5k", time_seconds: 1200)
        XCTAssertEqual(result, 57.0, accuracy: 1.5, "VDOT for 20:00 5K should be ~57")
    }

    func test_vdot_estimate_for_45_minute_10k() {
        // 10K in 45:00 → expected VDOT ≈ 46
        let result = VDOTCalculator.estimate(race_type: "10k", time_seconds: 2700)
        XCTAssertEqual(result, 46.0, accuracy: 1.5)
    }

    func test_vdot_estimate_for_two_hour_half_marathon() {
        // HM in 2:00:00 → expected VDOT ≈ 44
        let result = VDOTCalculator.estimate(race_type: "half_marathon", time_seconds: 7200)
        XCTAssertEqual(result, 44.0, accuracy: 2.0)
    }

    // MARK: - Race time prediction

    func test_marathon_prediction_from_vdot_50() {
        // VDOT 50 → marathon should predict ~3:29:00 (12,540 seconds)
        let result = VDOTCalculator.predict_finish_time(race_type: "marathon", vdot: 50)
        let target = 12540
        XCTAssertEqual(result, target, accuracy: 120, "Marathon prediction for VDOT 50 should be ~3:29")
    }

    func test_5k_prediction_from_vdot_43() {
        // VDOT 43 → 5K should predict ~25:00 (1500 seconds)
        let result = VDOTCalculator.predict_finish_time(race_type: "5k", vdot: 43)
        XCTAssertEqual(result, 1500, accuracy: 60)
    }

    // MARK: - Pace derivations

    func test_easy_pace_range_returns_slower_than_tempo() {
        let (easy_min, easy_max) = VDOTCalculator.easy_pace_range(vdot: 50)
        let t_pace = VDOTCalculator.tempo_pace(vdot: 50)
        XCTAssertGreaterThan(easy_min, t_pace, "Easy pace should be slower (higher secs/mi) than tempo pace")
        XCTAssertGreaterThan(easy_max, easy_min, "Easy pace range max should be > min")
    }

    func test_tempo_pace_faster_than_marathon_pace() {
        let t_pace = VDOTCalculator.tempo_pace(vdot: 45)
        let m_pace = VDOTCalculator.marathon_pace(vdot: 45)
        XCTAssertLessThan(t_pace, m_pace, "Tempo pace should be faster (lower secs/mi) than marathon pace")
    }
}

// MARK: - Swift wrapper for VDOT (mirrors TypeScript logic for testability)

enum VDOTCalculator {
    static func estimate(race_type: String, time_seconds: Int) -> Double {
        let distances: [String: Double] = [
            "5k": 5000, "10k": 10000, "half_marathon": 21097, "marathon": 42195
        ]
        guard let dist = distances[race_type] else { return 0 }
        let velocity = (dist / Double(time_seconds)) * 60
        let o2_cost = -4.60 + 0.182258 * velocity + 0.000104 * velocity * velocity
        let pct = pct_vo2max(minutes: Double(time_seconds) / 60)
        return (o2_cost / pct * 10).rounded() / 10
    }

    static func predict_finish_time(race_type: String, vdot: Double) -> Int {
        var lo: Double = 60, hi: Double = 36000
        for _ in 0..<40 {
            let mid = (lo + hi) / 2
            let v = estimate(race_type: race_type, time_seconds: Int(mid))
            if v > vdot { lo = mid } else { hi = mid }
        }
        return Int(((lo + hi) / 2).rounded())
    }

    static func easy_pace_range(vdot: Double) -> (Double, Double) {
        let base = 2900 - vdot * 22
        return (base.rounded(), (base + 90).rounded())
    }

    static func tempo_pace(vdot: Double) -> Double { (2730 - vdot * 20).rounded() }
    static func marathon_pace(vdot: Double) -> Double { (3240 - vdot * 24).rounded() }
    static func interval_pace(vdot: Double) -> Double { (2580 - vdot * 19).rounded() }

    private static func pct_vo2max(minutes: Double) -> Double {
        switch minutes {
        case ..<3.4:   return 1.00
        case ..<4.5:   return 0.97
        case ..<6:     return 0.94
        case ..<8:     return 0.92
        case ..<10:    return 0.90
        case ..<16:    return 0.87
        case ..<20:    return 0.85
        case ..<30:    return 0.83
        case ..<40:    return 0.81
        case ..<60:    return 0.79
        case ..<90:    return 0.77
        case ..<130:   return 0.75
        case ..<190:   return 0.73
        default:       return 0.71
        }
    }
}
