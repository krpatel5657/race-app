import Foundation

/// Prevents the same cue type from firing more than once within a minimum interval.
/// Safety-critical cues always bypass the limiter.
final class CueRateLimiter {

    private let minimum_interval_seconds: TimeInterval
    private var last_fired: [String: Date] = [:]

    init(minimum_interval_seconds: TimeInterval = 30) {
        self.minimum_interval_seconds = minimum_interval_seconds
    }

    /// Returns only the cues that are allowed to fire right now.
    func filter(_ cues: [CoachingCue], now: Date = Date()) -> [CoachingCue] {
        var allowed: [CoachingCue] = []
        for cue in cues {
            if cue.is_safety_critical {
                allowed.append(cue)
                continue
            }
            let key = cue.type_key
            if let last = last_fired[key] {
                if now.timeIntervalSince(last) >= minimum_interval_seconds {
                    allowed.append(cue)
                    last_fired[key] = now
                }
                // else: skip — too soon
            } else {
                allowed.append(cue)
                last_fired[key] = now
            }
        }
        return allowed
    }

    /// Reset a specific key (e.g. on segment transition).
    func reset(key: String) {
        last_fired.removeValue(forKey: key)
    }

    /// Reset all state (e.g. on new run start).
    func reset_all() {
        last_fired.removeAll()
    }
}
