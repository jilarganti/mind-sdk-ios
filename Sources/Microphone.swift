import AVFoundation
import WebRTC

public class Microphone {

    private let peerConnectionFactory: RTCPeerConnectionFactory

    private var audioSource: RTCAudioSource!
    private var audioTrack: RTCAudioTrack!

    private var acquisitions: Int = 0

    init(_ peerConnectionFactory: RTCPeerConnectionFactory) {
        self.peerConnectionFactory = peerConnectionFactory
    }

    func acquire() {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        if (acquisitions == 0) {
            if (AVAudioSession.sharedInstance().recordPermission == .granted) {
                audioSource = peerConnectionFactory.audioSource(with: RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil))
                audioTrack = peerConnectionFactory.audioTrack(with: audioSource, trackId: UUID().uuidString)
            }
        }
        acquisitions += 1
    }

    func release() {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        precondition(acquisitions > 0, "Microphone should be acquired first")
        acquisitions -= 1
        if (acquisitions == 0) {
            if (audioTrack != nil) {
                audioTrack = nil // TODO: Is it enough for disposing the object
                audioSource = nil // TODO: Is it enough for disposing the object
            }
        }
    }

    func getAudioTrack() -> RTCAudioTrack! {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        return audioTrack
    }

}
