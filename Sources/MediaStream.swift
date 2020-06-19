import WebRTC

// Thread-Safety: any public method can be called on the main thread only
public class MediaStream: Hashable {

    @available(*, deprecated, message: "Use MindSDK.createMediaStream instead")
    public static func of(microphone: Microphone!, camera: Camera!) -> MediaStream {
        return MindSDK.createMediaStream(microphone, camera)
    }

    private var consumers = Set<AnyHashable>()

    private let audioSupplier: MediaStreamAudioSupplier!
    private let videoSupplier: MediaStreamVideoSupplier!

    private var audioTrack: RTCAudioTrack!
    private var videoTrack: RTCVideoTrack!

    private var audioMuted: Bool
    private var videoMuted: Bool

    private var mode: MediaStreamMode!

    init(_ audioSupplier: MediaStreamAudioSupplier!, _ videoSupplier: MediaStreamVideoSupplier!) {
        self.audioSupplier = audioSupplier
        self.videoSupplier = videoSupplier
        self.audioTrack = nil
        self.videoTrack = nil
        self.audioMuted = false
        self.videoMuted = false
        self.mode = MediaStreamMode.AUDIO_AND_VIDEO
    }

    /**
     * Returns the current {@link MediaStreamMode mode} of the media stream. The mode determines a set of tracks which
     * the stream should transmit to its consumers.
     *
     * - Returns: The current mode of the media stream.
     */
    public func getMode() -> MediaStreamMode {
        return mode
    }

    /**
     * Changes the {@link MediaStreamMode mode} of the media stream. The mode determines a set of tracks which the
     * stream should transmit to its consumers, i.e. it can be used to disable and enable video- or/and audio-track of
     * the stream, but it can not be used to force the stream to transmit the track which the stream has never had. The
     * mode can be changed at any time, even while the stream is being consumed.
     *
     * - Parameter mode: The mode which determines the sets of tracks which the stream should transmit to its consumers.
     */
    public func setMode(_ mode: MediaStreamMode) {
        if (self.mode != mode) {
            self.mode = mode
            if (consumers.count > 0) {
                if (audioSupplier != nil) {
                    if (mode.isStreamingAudio()) {
                        audioSupplier.addAudioConsumer(self)
                    } else {
                        audioSupplier.removeAudioConsumer(self)
                    }
                }
                if (videoSupplier != nil) {
                    if (mode.isStreamingVideo()) {
                        videoSupplier.addVideoConsumer(self)
                    } else {
                        videoSupplier.removeVideoConsumer(self)
                    }
                }
            }
        }
    }

    public func isAudioMuted() -> Bool {
        return audioMuted;
    }

    public func setAudioMuted(_ audioMuted: Bool) {
        self.audioMuted = audioMuted;
        if (audioTrack != nil) {
            audioTrack.isEnabled = !audioMuted;
        }
    }

    public func isVideoMuted() -> Bool {
        return videoMuted;
    }

    public func setVideoMuted(_ videoMuted: Bool) {
        self.videoMuted = videoMuted;
        if (videoTrack != nil) {
            videoTrack.isEnabled = !videoMuted;
        }
    }

    @available(*, deprecated, message: "There is no need to close MediaStream explicitly anymore because now it is closed automatically when the last consumer stops consuming the MediaStream.")
    public func close() {}

    func getAudioTrack() -> RTCAudioTrack! {
        return audioTrack
    }

    func setAudioTrack(_ audioTrack: RTCAudioTrack!) {
        if (self.audioTrack !== audioTrack) {
            self.audioTrack = audioTrack
            if (audioTrack != nil) {
                audioTrack.isEnabled = !audioMuted;
            }
            for consumer in consumers {
                (consumer as! MediaStreamConsumer).onMediaStreamChanged(self)
            }
        }
    }

    func getVideoTrack() -> RTCVideoTrack!  {
        return videoTrack
    }

    func setVideoTrack(_ videoTrack: RTCVideoTrack!) {
        if (self.videoTrack !== videoTrack) {
            self.videoTrack = videoTrack
            if (videoTrack != nil) {
                videoTrack.isEnabled = !videoMuted;
            }
            for consumer in consumers {
                (consumer as! MediaStreamConsumer).onMediaStreamChanged(self)
            }
        }
    }

    func isEmpty() -> Bool {
        return audioTrack == nil && videoTrack == nil
    }

    func acquire(_ consumer: MediaStreamConsumer) {
        if (consumers.isEmpty) {
            if (audioSupplier != nil) {
                if (mode.isStreamingAudio()) {
                    audioSupplier.addAudioConsumer(self)
                }
            }
            if (videoSupplier != nil) {
                if (mode.isStreamingVideo()) {
                    videoSupplier.addVideoConsumer(self)
                }
            }
        }
        consumers.insert(consumer as! AnyHashable)
    }

    func release(_ consumer: MediaStreamConsumer) {
        if (consumers.remove(consumer as! AnyHashable) != nil && consumers.isEmpty) {
            if (audioSupplier != nil) {
                audioSupplier.removeAudioConsumer(self)
            }
            if (videoSupplier != nil) {
                videoSupplier.removeVideoConsumer(self)
            }
        }
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }

    public static func == (lhs: MediaStream, rhs: MediaStream) -> Bool {
        return lhs === rhs
    }

}
