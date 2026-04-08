import AVFoundation
import Foundation

protocol SpeechCueServiceProtocol {
    func speak(_ cue: CoachingCue, style: String)
    func stop()
}

/// Converts CoachingCue values to spoken text via AVSpeechSynthesizer.
/// Coaching style ("supportive", "drill_sergeant", "minimal") affects wording.
final class SpeechCueService: NSObject, SpeechCueServiceProtocol {

    private let synthesizer = AVSpeechSynthesizer()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ cue: CoachingCue, style: String) {
        let text = utterance_text(for: cue, style: style)
        guard !text.isEmpty else { return }

        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = style == "drill_sergeant" ? 0.52 : 0.48
        utterance.pitchMultiplier = 1.0
        utterance.volume = 0.9

        // Interrupt any current speech only for safety criticals
        if cue.is_safety_critical {
            synthesizer.stopSpeaking(at: .immediate)
        }
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .word)
    }

    // MARK: - Text generation

    private func utterance_text(for cue: CoachingCue, style: String) -> String {
        switch cue {

        case .pace_too_fast(let seconds_over):
            let secs = Int(seconds_over.rounded())
            switch style {
            case "drill_sergeant": return "Slow down! You're \(secs) seconds too fast. Pull it back."
            case "minimal":        return "Ease up. \(secs) over pace."
            default:               return "You're running \(secs) seconds faster than target. Ease off a little."
            }

        case .pace_too_slow(let seconds_under):
            let secs = Int(seconds_under.rounded())
            switch style {
            case "drill_sergeant": return "Pick it up! \(secs) seconds slow. Move!"
            case "minimal":        return "Pick it up. \(secs) under pace."
            default:               return "You're \(secs) seconds behind target pace. You've got this — push a little."
            }

        case .split_complete(let split_number, let split_pace_secs):
            let pace_str = formatted_pace(split_pace_secs)
            switch style {
            case "drill_sergeant": return "Mile \(split_number) done. \(pace_str) per mile. Keep moving."
            case "minimal":        return "Mile \(split_number). \(pace_str)."
            default:               return "Mile \(split_number) complete! Pace: \(pace_str) per mile. Great work."
            }

        case .interval_transition(let next_segment_index):
            return "Segment \(next_segment_index + 1) starting now."

        case .distance_marker(let miles):
            let miles_str = miles == miles.rounded() ? "\(Int(miles))" : String(format: "%.1f", miles)
            return "\(miles_str) miles."

        case .heart_rate_zone_change(let zone):
            switch zone {
            case .zone1: return "Heart rate in recovery zone."
            case .zone2: return "Heart rate in aerobic zone."
            case .zone3: return "Heart rate in tempo zone."
            case .zone4: return "Heart rate in threshold zone."
            case .zone5: return "Heart rate in max zone."
            }

        case .safety_critical(let message):
            return message
        }
    }

    private func formatted_pace(_ secs: Double) -> String {
        let total = Int(secs.rounded())
        let m = total / 60
        let s = total % 60
        return String(format: "%d:%02d", m, s)
    }
}

// MARK: - Delegate (optional future use for queueing)

extension SpeechCueService: AVSpeechSynthesizerDelegate {
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {}
}

// MARK: - Mock

final class MockSpeechCueService: SpeechCueServiceProtocol {
    var spoken_cues: [CoachingCue] = []
    var stop_called = false

    func speak(_ cue: CoachingCue, style: String) {
        spoken_cues.append(cue)
    }

    func stop() {
        stop_called = true
    }
}
