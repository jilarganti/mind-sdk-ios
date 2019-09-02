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

    @available(*, deprecated, message: "Use setMediaStream method of Me class instead")
    public func setMuted(muted: Bool) {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        self.muted = muted
        if (acquisitions > 0) {
            audioTrack.isEnabled = !muted
        }
    }

    func acquire() {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        if (acquisitions == 0) {
            audioSource = peerConnectionFactory.audioSource(with: RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil))
            audioTrack = peerConnectionFactory.audioTrack(with: audioSource, trackId: UUID().uuidString)
            audioTrack.isEnabled = !muted
        }
        acquisitions += 1
    }

    func release() {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        precondition(acquisitions > 0, "Microphone should be acquired first")
        acquisitions -= 1
        if (acquisitions == 0) {
            audioTrack = nil // TODO: Is it enough for disposing the object
            audioSource = nil // TODO: Is it enough for disposing the object
        }
    }

    func getAudioTrack() -> RTCAudioTrack {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        precondition(audioTrack != nil, "Microphone should be acquired first")
        return audioTrack
    }

}
