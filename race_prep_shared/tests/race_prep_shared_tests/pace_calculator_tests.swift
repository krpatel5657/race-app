import XCTest
@testable import RacePrepShared

final class PaceCalculatorTests: XCTestCase {

    // MARK: - avgPace

    func test_avg_pace_exact_10_min_mile() {
        let pace = PaceCalculator.avgPace(distanceMiles: 1.0, durationSeconds: 600)
        XCTAssertEqual(pace, 600.0, accuracy: 0.1)
    }

    func test_avg_pace_3_miles_in_30_minutes() {
        let pace = PaceCalculator.avgPace(distanceMiles: 3.0, durationSeconds: 1800)
        XCTAssertEqual(pace, 600.0, accuracy: 0.1)
    }

    func test_avg_pace_zero_distance_returns_zero() {
        let pace = PaceCalculator.avgPace(distanceMiles: 0.0, durationSeconds: 600)
        XCTAssertEqual(pace, 0.0)
    }

    // MARK: - formatPace

    func test_format_pace_10_min_mile() {
        let formatted = PaceCalculator.formatPace(secondsPerMile: 600)
        XCTAssertEqual(formatted, "10:00/mi")
    }

    func test_format_pace_9_41_per_mile() {
        let formatted = PaceCalculator.formatPace(secondsPerMile: 581)
        XCTAssertEqual(formatted, "9:41/mi")
    }

    func test_format_pace_zero_returns_placeholder() {
        let formatted = PaceCalculator.formatPace(secondsPerMile: 0)
        XCTAssertEqual(formatted, "--:--/mi")
    }

    // MARK: - formatDuration

    func test_format_duration_under_one_hour() {
        let formatted = PaceCalculator.formatDuration(seconds: 1800)
        XCTAssertEqual(formatted, "30:00")
    }

    func test_format_duration_over_one_hour() {
        let formatted = PaceCalculator.formatDuration(seconds: 3661)
        XCTAssertEqual(formatted, "1:01:01")
    }

    func test_format_duration_exactly_one_hour() {
        let formatted = PaceCalculator.formatDuration(seconds: 3600)
        XCTAssertEqual(formatted, "1:00:00")
    }

    // MARK: - crossedMileBoundary

    func test_crossed_mile_boundary_detects_crossing() {
        let crossed = PaceCalculator.crossedMileBoundary(oldMiles: 0.95, newMiles: 1.05)
        XCTAssertEqual(crossed, 1)
    }

    func test_crossed_mile_boundary_no_crossing() {
        let crossed = PaceCalculator.crossedMileBoundary(oldMiles: 0.5, newMiles: 0.9)
        XCTAssertNil(crossed)
    }

    func test_crossed_mile_boundary_detects_third_mile() {
        let crossed = PaceCalculator.crossedMileBoundary(oldMiles: 2.98, newMiles: 3.02)
        XCTAssertEqual(crossed, 3)
    }

    func test_crossed_mile_boundary_at_start_returns_nil() {
        let crossed = PaceCalculator.crossedMileBoundary(oldMiles: 0.0, newMiles: 0.0)
        XCTAssertNil(crossed)
    }

    // MARK: - Conversions

    func test_miles_to_km_conversion() {
        XCTAssertEqual(PaceCalculator.milesToKm(1.0), 1.60934, accuracy: 0.0001)
    }

    func test_km_to_miles_conversion() {
        XCTAssertEqual(PaceCalculator.kmToMiles(1.60934), 1.0, accuracy: 0.0001)
    }
}
