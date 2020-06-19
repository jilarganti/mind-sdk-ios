import WebRTC
import Promises

// Thread-Safety: any method can be called on the main thread only
public class Microphone: MediaStreamAudioSupplier {

    private var consumers = Set<MediaStream>()

    private let peerConnectionFactory: RTCPeerConnectionFactory

    private var audioSource: RTCAudioSource!
    private var audioTrack: RTCAudioTrack!

    private let autoAcquiring: Bool

    init(_ peerConnectionFactory: RTCPeerConnectionFactory, _ autoAcquiring: Bool) {
        self.peerConnectionFactory = peerConnectionFactory
        self.autoAcquiring = autoAcquiring
    }

    public func acquire() -> Promise<Void> {
        if (audioTrack != nil) {
            return Promise(())
        }
        if (AVAudioSession.sharedInstance().recordPermission != .granted) {
            return Promise(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Can't acquire microphone: permission denied"]))
        }
        audioSource = peerConnectionFactory.audioSource(with: RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil))
        audioTrack = peerConnectionFactory.audioTrack(with: audioSource, trackId: UUID().uuidString)
        fireAudioTrack(audioTrack)
        return Promise(())
    }

    public func release() {
        if (audioTrack != nil) {
            fireAudioTrack(nil)
            audioTrack = nil
            audioSource = nil
        }
    }

    public func addAudioConsumer(_ consumer: MediaStream) {
        if (autoAcquiring && consumers.count == 0) {
            acquire()
        }
        if (consumers.insert(consumer).inserted) {
            consumer.onAudioTrack(audioTrack)
        }
    }

    public func removeAudioConsumer(_ consumer: MediaStream) {
        if (consumers.remove(consumer) != nil) {
            consumer.onAudioTrack(nil)
        }
        if (autoAcquiring && consumers.count == 0) {
            release()
        }
    }

    private func fireAudioTrack(_ audioTrack: RTCAudioTrack!) {
        for consumer in consumers {
            consumer.onAudioTrack(audioTrack)
        }
    }

}
