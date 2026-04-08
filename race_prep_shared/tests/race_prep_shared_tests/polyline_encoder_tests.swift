import XCTest
import CoreLocation
@testable import RacePrepShared

final class PolylineEncoderTests: XCTestCase {

    // MARK: - Roundtrip accuracy

    func test_roundtrip_preserves_coordinates_within_1_meter() {
        let originals: [CLLocationCoordinate2D] = [
            CLLocationCoordinate2D(latitude: 37.7749, longitude: -122.4194),
            CLLocationCoordinate2D(latitude: 37.7750, longitude: -122.4195),
            CLLocationCoordinate2D(latitude: 37.7755, longitude: -122.4200),
            CLLocationCoordinate2D(latitude: 37.7760, longitude: -122.4210),
            CLLocationCoordinate2D(latitude: 37.7765, longitude: -122.4220),
        ]

        let encoded = PolylineEncoder.encode(originals)
        let decoded = PolylineEncoder.decode(encoded)

        XCTAssertEqual(decoded.count, originals.count)

        for (original, result) in zip(originals, decoded) {
            let origin = CLLocation(latitude: original.latitude, longitude: original.longitude)
            let decoded_loc = CLLocation(latitude: result.latitude, longitude: result.longitude)
            let error_meters = origin.distance(from: decoded_loc)
            XCTAssertLessThanOrEqual(error_meters, 1.0,
                "Coordinate error (\(error_meters)m) exceeds 1m threshold")
        }
    }

    func test_empty_array_encodes_to_empty_string() {
        let encoded = PolylineEncoder.encode([])
        XCTAssertTrue(encoded.isEmpty)
    }

    func test_empty_string_decodes_to_empty_array() {
        let decoded = PolylineEncoder.decode("")
        XCTAssertTrue(decoded.isEmpty)
    }

    func test_single_coordinate_roundtrip() {
        let coord = CLLocationCoordinate2D(latitude: 40.7128, longitude: -74.0060)
        let encoded = PolylineEncoder.encode([coord])
        let decoded = PolylineEncoder.decode(encoded)
        XCTAssertEqual(decoded.count, 1)
        XCTAssertEqual(decoded[0].latitude, coord.latitude, accuracy: 0.00001)
        XCTAssertEqual(decoded[0].longitude, coord.longitude, accuracy: 0.00001)
    }

    func test_known_google_encoded_polyline() {
        // Known test vector: `_p~iF~ps|U_ulLnnqC_mqNvxq`@` encodes 3 points
        let known = "_p~iF~ps|U_ulLnnqC_mqNvxq`@"
        let decoded = PolylineEncoder.decode(known)
        XCTAssertEqual(decoded.count, 3)
        XCTAssertEqual(decoded[0].latitude, 38.5, accuracy: 0.001)
        XCTAssertEqual(decoded[0].longitude, -120.2, accuracy: 0.001)
        XCTAssertEqual(decoded[1].latitude, 40.7, accuracy: 0.001)
        XCTAssertEqual(decoded[1].longitude, -120.95, accuracy: 0.001)
    }

    // MARK: - 100-point stress test

    func test_100_point_roundtrip() {
        var coords: [CLLocationCoordinate2D] = []
        for i in 0..<100 {
            coords.append(CLLocationCoordinate2D(
                latitude:  37.7749 + Double(i) * 0.0001,
                longitude: -122.4194 + Double(i) * 0.0001
            ))
        }
        let encoded = PolylineEncoder.encode(coords)
        let decoded = PolylineEncoder.decode(encoded)
        XCTAssertEqual(decoded.count, 100)
        for (orig, dec) in zip(coords, decoded) {
            let o = CLLocation(latitude: orig.latitude, longitude: orig.longitude)
            let d = CLLocation(latitude: dec.latitude, longitude: dec.longitude)
            XCTAssertLessThanOrEqual(o.distance(from: d), 1.0)
        }
    }
}
