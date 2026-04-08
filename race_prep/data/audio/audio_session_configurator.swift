import AVFoundation
import Foundation

/// Configures the AVAudioSession so coaching speech cues mix with user's music
/// rather than interrupting it. Must be called once before any AVSpeechSynthesizer use.
enum AudioSessionConfigurator {

    /// Call during app launch or before the first coaching cue.
    /// Using .playback + .mixWithOthers is the critical combination:
    /// .playback allows audio while screen is locked;
    /// .mixWithOthers prevents ducking/pausing the user's music.
    static func configure_for_coaching() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, options: [.mixWithOthers, .duckOthers])
            try session.setActive(true)
        } catch {
            // Non-fatal — coaching cues will still attempt to play
            print("[AudioSession] Failed to configure: \(error.localizedDescription)")
        }
    }

    /// Call when the run ends and coaching is no longer needed,
    /// to release the audio session for other apps.
    static func deactivate() {
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            print("[AudioSession] Failed to deactivate: \(error.localizedDescription)")
        }
    }

    /// Handles AVAudioSessionInterruptionNotification (e.g. phone call).
    /// Returns a NotificationCenter observer token — retain it to keep listening.
    static func observe_interruptions(handler: @escaping (_ resumed: Bool) -> Void) -> NSObjectProtocol {
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { notification in
            guard let type_value = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let interruption_type = AVAudioSession.InterruptionType(rawValue: type_value)
            else { return }

            switch interruption_type {
            case .began:
                handler(false)
            case .ended:
                // Attempt to reactivate and resume
                try? AVAudioSession.sharedInstance().setActive(true)
                handler(true)
            @unknown default:
                break
            }
        }
    }
}
