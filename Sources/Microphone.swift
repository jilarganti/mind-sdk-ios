import AVFoundation
import WebRTC

// Thread-Safety: any method can be called on the main thread only
public class Microphone: MediaStreamAudioSupplier {

    private var consumers = Set<MediaStream>()

    private let peerConnectionFactory: RTCPeerConnectionFactory

    private var audioSource: RTCAudioSource!
    private var audioTrack: RTCAudioTrack!

    init(_ peerConnectionFactory: RTCPeerConnectionFactory) {
        self.peerConnectionFactory = peerConnectionFactory
    }

    func acquire() {
        if (AVAudioSession.sharedInstance().recordPermission == .granted) {
            if (audioSource == nil) {
                audioSource = peerConnectionFactory.audioSource(with: RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil))
                audioTrack = peerConnectionFactory.audioTrack(with: audioSource, trackId: UUID().uuidString)
                fireAudioTrack(audioTrack)
            }
        }
    }

    func release() {
        if (audioTrack != nil) {
            fireAudioTrack(nil)
            audioTrack = nil
            audioSource = nil
        }
    }

    public func addAudioConsumer(_ consumer: MediaStream) {
        if (consumers.count == 0) {
            acquire()
        }
        if (consumers.insert(consumer).inserted) {
            consumer.setAudioTrack(audioTrack)
        }
    }

    public func removeAudioConsumer(_ consumer: MediaStream) {
        if (consumers.remove(consumer) != nil) {
            consumer.setAudioTrack(nil)
        }
        if (consumers.count == 0) {
            release()
        }
    }

    private func fireAudioTrack(_ audioTrack: RTCAudioTrack!) {
        for consumer in consumers {
            consumer.setAudioTrack(audioTrack)
        }
    }

}
