import WebRTC
import Promises

/**
 * ***
 * Microphone class is used for representing the microphone of the iOS device. The instance of Microphone class that
 * represent the built-in microphone can be got with [getMicrophone](x-source-tag://MindSDK.getMicrophone) method of
 * [MindSDK](x-source-tag://MindSDK) class. Microphone class implements
 * [MediaStreamAudioSupplier](x-source-tag://MediaStreamAudioSupplier) interface, so it can be used as a source of
 * audio for local [MediaStream](x-source-tag://MediaStream).
 *
 * ```
 * let microphone = MindSDK.getMicrophone()
 * MediaStream myStream = MindSDK.createMediaStream(microphone, nil)
 * me.setMediaStream(myStream)
 * microphone.acquire().catch({ error in
 *     print("Microphone can't be acquired: \(error)")
 * })
 * ```
 *
 * Thread-Safety: all methods of Microphone class can be called on the main thread only. Calling these methods on
 * another thread will result in an `Error` or undefined behavior.
 *
 * - Tag: Microphone
 */
public class Microphone: MediaStreamAudioSupplier {

    private var consumers = Set<MediaStream>()

    private let peerConnectionFactory: RTCPeerConnectionFactory

    private var audioSource: RTCAudioSource!
    private var audioBuffer: MediaStreamAudioBuffer!

    init(_ peerConnectionFactory: RTCPeerConnectionFactory) {
        self.peerConnectionFactory = peerConnectionFactory
    }

    /**
     * Starts microphone recording. This is an asynchronous operation which assumes acquiring the underlying microphone
     * device and distributing microphone's audio among all [consumers](x-source-tag://MediaStream). This method
     * returns a `Promise` which resolves with no value (if the microphone recording starts successfully) or rejects
     * with an `Error` (if there is no permission to access the microphone or if the microphone was unplugged). If the
     * microphone recording has been already started, this method returns already resolved `Promise`.
     *
     * - Returns: The promise that either resolves with no value or rejects with an `Error`.
     *
     * - Tag: Microphone.acquire
     */
    public func acquire() -> Promise<Void> {
        if (audioBuffer != nil) {
            return Promise(())
        }
        if (AVAudioSession.sharedInstance().recordPermission != .granted) {
            return Promise(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Can't acquire microphone: permission denied"]))
        }
        audioSource = peerConnectionFactory.audioSource(with: RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil))
        audioBuffer = MediaStreamAudioBuffer(peerConnectionFactory.audioTrack(with: audioSource, trackId: UUID().uuidString), false)
        fireAudioBuffer(audioBuffer)
        return Promise(())
    }

    /**
     * Stops microphone recording. This is a synchronous operation which assumes revoking the previously distributed
     * microphone's audio and releasing the underlying microphone device. The stopping is idempotent: the method does
     * nothing if the microphone is not acquired.
     *
     * - Tag: Microphone.release
     */
    public func release() {
        if (audioBuffer != nil) {
            fireAudioBuffer(nil)
            audioBuffer = nil
            audioSource = nil
        }
    }

    public func addAudioConsumer(_ consumer: MediaStream) {
        if (consumers.insert(consumer).inserted) {
            consumer.onAudioBuffer(audioBuffer)
        }
    }

    public func removeAudioConsumer(_ consumer: MediaStream) {
        if (consumers.remove(consumer) != nil) {
            consumer.onAudioBuffer(nil)
        }
    }

    private func fireAudioBuffer(_ audioBuffer: MediaStreamAudioBuffer!) {
        for consumer in consumers {
            consumer.onAudioBuffer(audioBuffer)
        }
    }

}
