import CoreLocation
import Foundation

protocol GPSTrackingProtocol {
    func start()
    func pause()
    func resume()
    func stop() -> [CLLocation]
    var on_location_update: ((CLLocation) -> Void)? { get set }
}

final class GPSTrackingService: NSObject, GPSTrackingProtocol, CLLocationManagerDelegate {
    var on_location_update: ((CLLocation) -> Void)?

    private let location_manager = CLLocationManager()
    private var location_buffer: [CLLocation] = []
    private var is_paused = false

    override init() {
        super.init()
        configure()
    }

    // MARK: - Configuration

    private func configure() {
        location_manager.delegate = self
        location_manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        location_manager.distanceFilter = 5                          // meters
        location_manager.pausesLocationUpdatesAutomatically = false  // TRAP: must be false
        location_manager.allowsBackgroundLocationUpdates = true      // TRAP: must be true for lock-screen tracking
        location_manager.activityType = .fitness
    }

    // MARK: - GPSTrackingProtocol

    func start() {
        location_buffer.removeAll()
        is_paused = false
        location_manager.startUpdatingLocation()
    }

    func pause() {
        is_paused = true
    }

    func resume() {
        is_paused = false
    }

    func stop() -> [CLLocation] {
        location_manager.stopUpdatingLocation()
        return location_buffer
    }

    // MARK: - CLLocationManagerDelegate

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard !is_paused else { return }
        for location in locations {
            guard location.horizontalAccuracy < 50 else { continue } // filter poor fixes
            location_buffer.append(location)
            on_location_update?(location)
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Log but don't crash — GPS failures are handled via state machine in RunTrackingViewModel
        print("[GPS] Location error: \(error.localizedDescription)")
    }
}

// MARK: - Mock for testing

final class MockGPSTrackingService: GPSTrackingProtocol {
    var on_location_update: ((CLLocation) -> Void)?
    private(set) var did_start = false
    private(set) var did_stop = false
    var simulated_locations: [CLLocation] = []

    func start() {
        did_start = true
        for loc in simulated_locations { on_location_update?(loc) }
    }
    func pause() {}
    func resume() {}
    func stop() -> [CLLocation] {
        did_stop = true
        return simulated_locations
    }
}
