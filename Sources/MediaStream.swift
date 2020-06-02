import WebRTC

// Thread-Safety: any public method can be called on the main thread only
public class MediaStream {

    @available(*, deprecated, message: "Use MindSDK.createMediaStream instead")
    public static func of(microphone: Microphone!, camera: Camera!) -> MediaStream {
        return MindSDK.createMediaStream(microphone: microphone, camera: camera)
    }

    private var consumers = Set<AnyHashable>()

    private var audioTrack: RTCAudioTrack!
    private var videoTrack: RTCVideoTrack!

    private var mode: StreamingMode!

    init() {
        self.audioTrack = nil
        self.videoTrack = nil
    }

    var onConsumptionStarted: (() -> Void) = { preconditionFailure("Abstract onConsumptionStarted should be implemented") }
    var onModeChanged: (() -> Void) = { preconditionFailure("Abstract onModeChanged should be implemented") }
    var onConsumptionStopped: (() -> Void) = { preconditionFailure("Abstract onConsumptionStopped should be implemented") }

    func getMode() -> StreamingMode {
        return mode
    }

    func setMode(_ mode: StreamingMode) {
        if (self.mode != mode) {
            self.mode = mode
            if (consumers.count > 0) {
                onModeChanged()
            }
        }
    }

    @available(*, deprecated, message: "There is no need to close MediaStream explicitly anymore because now it is closed automatically when the last consumer stops consuming the MediaStream.")
    public func close() {}

    func getAudioTrack() -> RTCAudioTrack! {
        return audioTrack
    }

    func setAudioTrack(_ newAudioTrack: RTCAudioTrack!) {
        let oldAudioTrack = audioTrack
        if (newAudioTrack !== oldAudioTrack) {
            audioTrack = newAudioTrack
            for consumer in consumers {
                (consumer as! MediaStreamConsumer).onAudioTrackReplaced(newAudioTrack, oldAudioTrack)
            }
        }
    }

    func getVideoTrack() -> RTCVideoTrack!  {
        return videoTrack
    }

    func setVideoTrack(_ newVideoTrack: RTCVideoTrack!) {
        let oldVideoTrack = videoTrack
        if (newVideoTrack !== oldVideoTrack) {
            videoTrack = newVideoTrack
            for consumer in consumers {
                (consumer as! MediaStreamConsumer).onVideoTrackReplaced(newVideoTrack, oldVideoTrack)
            }
        }
    }

    func isEmpty() -> Bool {
        return audioTrack == nil && videoTrack == nil
    }

    func acquire(_ consumer: MediaStreamConsumer) {
        if (consumers.isEmpty) {
            onConsumptionStarted()
            consumers.insert(consumer as! AnyHashable)
        }
    }

    func release(_ consumer: MediaStreamConsumer) {
        if (consumers.remove(consumer as! AnyHashable) != nil && consumers.isEmpty) {
            onConsumptionStopped()
        }
    }

}
