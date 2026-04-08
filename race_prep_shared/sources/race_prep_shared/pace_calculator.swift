import Foundation

/// Pure pace and distance calculation utilities.
/// Shared across the main app, coaching engine, and widget extension.
public enum PaceCalculator {

    // MARK: - Core calculations

    /// Returns average pace in seconds per mile.
    public static func avgPace(distanceMiles: Double, durationSeconds: Int) -> Double {
        guard distanceMiles > 0 else { return 0 }
        return Double(durationSeconds) / distanceMiles
    }

    /// Returns current pace from a recent distance/time window.
    public static func currentPace(recentDistanceMiles: Double, recentDurationSeconds: Double) -> Double {
        guard recentDistanceMiles > 0 else { return 0 }
        return recentDurationSeconds / recentDistanceMiles
    }

    // MARK: - Formatting

    /// Formats seconds-per-mile as "M:SS/mi".
    public static func formatPace(secondsPerMile: Double) -> String {
        guard secondsPerMile > 0, secondsPerMile.isFinite else { return "--:--/mi" }
        let minutes = Int(secondsPerMile) / 60
        let seconds = Int(secondsPerMile) % 60
        return String(format: "%d:%02d/mi", minutes, seconds)
    }

    /// Formats seconds-per-kilometer as "M:SS/km".
    public static func formatPaceKm(secondsPerKm: Double) -> String {
        guard secondsPerKm > 0, secondsPerKm.isFinite else { return "--:--/km" }
        let minutes = Int(secondsPerKm) / 60
        let seconds = Int(secondsPerKm) % 60
        return String(format: "%d:%02d/km", minutes, seconds)
    }

    /// Formats a duration in seconds as "H:MM:SS" or "M:SS".
    public static func formatDuration(seconds: Int) -> String {
        if seconds >= 3600 {
            let h = seconds / 3600
            let m = (seconds % 3600) / 60
            let s = seconds % 60
            return String(format: "%d:%02d:%02d", h, m, s)
        } else {
            let m = seconds / 60
            let s = seconds % 60
            return String(format: "%d:%02d", m, s)
        }
    }

    // MARK: - Conversions

    public static func milesToKm(_ miles: Double) -> Double { miles * 1.60934 }
    public static func kmToMiles(_ km: Double) -> Double { km / 1.60934 }

    public static func pacePerMileToPerKm(_ secsPerMile: Double) -> Double {
        secsPerMile / 1.60934
    }

    // MARK: - Split detection

    /// Returns the mile number if the distance update crossed a whole-mile boundary.
    public static func crossedMileBoundary(oldMiles: Double, newMiles: Double) -> Int? {
        let oldBoundary = Int(oldMiles)
        let newBoundary = Int(newMiles)
        guard newBoundary > oldBoundary, newMiles > 0 else { return nil }
        return newBoundary
    }
}
