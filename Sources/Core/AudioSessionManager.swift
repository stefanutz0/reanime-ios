import AVFoundation

/// Configures AVAudioSession so HTML5 / native video playback supports
/// Picture-in-Picture (PiP) and continues smoothly when switching apps.
final class AudioSessionManager {
    static let shared = AudioSessionManager()
    private init() {}

    func configureForPlayback() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .moviePlayback, options: [])
            try session.setActive(true)
        } catch {
            print("[AudioSessionManager] Failed to configure audio session: \(error.localizedDescription)")
        }
    }
}
