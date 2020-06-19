import AVFoundation
import WebRTC

// Thread-Safety: any method can be called on the main thread only
public class Microphone: MediaStreamSupplier {

    private let peerConnectionFactory: RTCPeerConnectionFactory

    private var audioSource: RTCAudioSource!
    private var audioTrack: RTCAudioTrack!

    init(_ peerConnectionFactory: RTCPeerConnectionFactory) {
        self.peerConnectionFactory = peerConnectionFactory
        super.init(true, false)
    }

    override func acquire() {
        if (AVAudioSession.sharedInstance().recordPermission == .granted) {
            if (audioSource == nil) {
                audioSource = peerConnectionFactory.audioSource(with: RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil))
                audioTrack = peerConnectionFactory.audioTrack(with: audioSource, trackId: UUID().uuidString)
                fireAudioTrack(audioTrack)
            }
        }
    }

    override func release() {
        if (audioTrack != nil) {
            fireAudioTrack(nil)
            audioTrack = nil
            audioSource = nil
        }
    }

    override func getAudioTrack() -> RTCAudioTrack! {
        return audioTrack
    }

}
