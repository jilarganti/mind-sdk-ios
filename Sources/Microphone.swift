import AVFoundation
import WebRTC

// Thread-Safety: any method can be called on the main thread only
public class Microphone {

    private let peerConnectionFactory: RTCPeerConnectionFactory

    private var audioSource: RTCAudioSource!

    private var acquisitions: Int = 0

    init(_ peerConnectionFactory: RTCPeerConnectionFactory) {
        self.peerConnectionFactory = peerConnectionFactory
    }

    func acquire() {
        if (acquisitions == 0) {
            if (AVAudioSession.sharedInstance().recordPermission == .granted) {
                audioSource = peerConnectionFactory.audioSource(with: RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil))
            }
        }
        acquisitions += 1
    }

    func release() {
        precondition(acquisitions > 0, "Microphone should be acquired first")
        acquisitions -= 1
        if (acquisitions == 0) {
            if (audioSource != nil) {
                audioSource = nil
            }
        }
    }

    func getAudioSource() -> RTCAudioSource! {
        return audioSource
    }

}
