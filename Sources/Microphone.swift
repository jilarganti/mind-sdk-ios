import WebRTC

public class Microphone {
    
    private let peerConnectionFactory: RTCPeerConnectionFactory
    
    private var audioSource: RTCAudioSource!
    private var audioTrack: RTCAudioTrack!
    
    private var muted: Bool = false
    
    private var acquisitions: Int = 0
    
    init(_ peerConnectionFactory: RTCPeerConnectionFactory) {
        self.peerConnectionFactory = peerConnectionFactory
    }

    // TODO: Synchronized
    public func setMuted(muted: Bool) {
        self.muted = muted
        if (acquisitions > 0) {
            audioTrack.isEnabled = !muted
        }
    }

    // TODO: Synchronized
    func acquire() {
        if (acquisitions == 0) {
            audioSource = peerConnectionFactory.audioSource(with: RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil))
            audioTrack = peerConnectionFactory.audioTrack(with: audioSource, trackId: UUID().uuidString)
            audioTrack.isEnabled = !muted
        }
        acquisitions += 1
    }
    
    // TODO: Synchronized
    func release() {
        if (acquisitions == 0) {
            fatalError("Microphone should be acquired first")
        }
        acquisitions -= 1
        if (acquisitions == 0) {
            audioTrack = nil // TODO: Is it enough for disposing the object
            audioSource = nil // TODO: Is it enough for disposing the object
        }
    }

    // TODO: Synchronized
    func getAudioTrack() -> RTCAudioTrack {
        if (audioTrack == nil) {
            fatalError("Microphone should be acquired first")
        }
        return audioTrack
    }

}
