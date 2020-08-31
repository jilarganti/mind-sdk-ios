import WebRTC

/**
 * ***
 * MediaStream class is used for representing audio/video content which participants can send and receive. It can
 * contain one audio and one video only. There are two types of media streams: local and remote. The distinction is
 * nominal — still there is only one class to represent both of them.
 *
 * Local media streams are created explicitly with a help of
 * [createMediaStream](x-source-tag://MindSDK.createMediaStream) method of [MindSDK](x-source-tag://MindSDK) class.
 * They can contains audio/video from local suppliers only (such as [Microphone](x-source-tag://Microphone) and
 * [Camera](x-source-tag://Camera)). Local media streams are intended to be
 * [streamed on behalf of the local participant](x-source-tag://Me.setMediaStream) only.
 *
 * Remote media streams contain audio/video of remote participants or the conference. The primary and the secondary
 * media streams of any remote participant
 * can be got with help of [getMediaStream](x-source-tag://Participant.getMediaStream) or
 * [getSecondaryMediaStream](x-source-tag://Participant.getSecondaryMediaStream) methods of
 * [Participant](x-source-tag://Participant) class, respectively. The media stream of the conference can be got with
 * [getMediaStream](x-source-tag://Conference.getMediaStream) method of [Conference](x-source-tag://Conference) class.
 *
 * Any media stream can be played with [Video](x-source-tag://Video) or [Audio](x-source-tag://Audio) classes. Keep in
 * mind that [Video](x-source-tag://Video) tries to play (tries to consume) audio and video of the media stream,
 * whereas [Audio](x-source-tag://Audio) tries to play (tries to consumes) audio only of the media stream. This means
 * that if you want to play only audio of a remote media stream, it is better to play it with
 * [Audio](x-source-tag://Audio) instead of playing it with invisible [Video](x-source-tag://Video) because the latter
 * will force underlying WebRTC connection to receive and decode both audio and video.
 *
 * ```
 * @IBOutlet var myVideo: Video!
 * @IBOutlet var participantVideo: Video!
 *
 * ...
 *
 * let me = conference.getMe()
 *
 * // We assume that microphone and camera have been already acquired or will be acquired later
 * let myStream = MindSDK.createMediaStream(microphone, camera)
 * me.setMediaStream(myStream)
 * self.myVideo.setMediaStream(myStream)
 *
 * if let participant = conference.getParticipantById("<PARTICIPANT_ID>") {
 *     self.participantVideo.setMediaStream(participant.getMediaStream())
 * }
 *
 * ...
 *
 * let conferenceAudio = Audio()
 * conferenceAudio.setMediaStream(conference.getMediaStream())
 * ```
 *
 * Thread-Safety: all methods of MediaStream class can be called on the main thread only. Calling these methods on
 * another thread will result in an `Error` or undefined behavior.
 *
 * - Tag: MediaStream
 */
public class MediaStream: Hashable {

    @available(*, deprecated, message: "Use MindSDK.createMediaStream instead")
    public static func of(microphone: Microphone!, camera: Camera!) -> MediaStream {
        return MindSDK.createMediaStream(microphone, camera)
    }

    private var audioConsumers = [AnyHashable: Double]()
    private var videoConsumers = Set<AnyHashable>()

    private let audioSupplier: MediaStreamAudioSupplier!
    private let videoSupplier: MediaStreamVideoSupplier!

    private var audioStatistics: MediaStreamAudioStatistics
    private var videoStatistics: MediaStreamVideoStatistics

    private var audioTrack: RTCAudioTrack!
    private var videoTrack: RTCVideoTrack!

    private var audioMuted: Bool
    private var videoMuted: Bool

    private var mode: MediaStreamMode!

    init(_ audioSupplier: MediaStreamAudioSupplier!, _ videoSupplier: MediaStreamVideoSupplier!) {
        self.audioSupplier = audioSupplier
        self.videoSupplier = videoSupplier
        self.audioStatistics = MediaStreamAudioStatistics(0, 0, 0, 0, 0, 0, 0, 0, 0, [])
        self.videoStatistics = MediaStreamVideoStatistics(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, [])
        self.audioTrack = nil
        self.videoTrack = nil
        self.audioMuted = false
        self.videoMuted = false
        self.mode = MediaStreamMode.AUDIO_AND_VIDEO
    }

    /**
     * Returns the latest [audio statistics](x-source-tag://MediaStreamAudioStatistics) of the media stream. The
     * statistics consists of instant and cumulative measures of the network connection which is currently used for
     * transmitting the audio of the media stream.
     *
     * - Returns: The latest audio statistics of the media stream.
     *
     * - Tag: MediaStream.getAudioStatistics
     */
    public func getAudioStatistics() -> MediaStreamAudioStatistics {
        return audioStatistics
    }

    /**
     * Returns the latest [video statistics](x-source-tag://MediaStreamVideoStatistics) of the media stream. The
     * statistics consists of instant and cumulative measures of the network connection which is currently used for
     * transmitting the video of the media stream.
     *
     * - Returns: The latest video statistics of the media stream.
     *
     * - Tag: MediaStream.getVideoStatistics
     */
    public func getVideoStatistics() -> MediaStreamVideoStatistics {
        return videoStatistics
    }

    @available(*, deprecated)
    public func getMode() -> MediaStreamMode {
        return mode
    }

    @available(*, deprecated, message: "Now SDK enables and disalbes tracks in all remote streams on its own automatically. To enable disable tracks in local streams you should use `acquire` and `release` methods of corresponding supplier")
    public func setMode(_ mode: MediaStreamMode) {
        if (self.mode != mode) {
            self.mode = mode
            if (audioConsumers.count > 0) {
                if (audioSupplier != nil) {
                    if (mode.isStreamingAudio()) {
                        audioSupplier.addAudioConsumer(self)
                    } else {
                        audioSupplier.removeAudioConsumer(self)
                    }
                }
            }
            if (videoConsumers.count > 0) {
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

    @available(*, deprecated, message: "The corresponding MediaStreamAudioSupplier should control audio of the media stream instead.")
    public func isAudioMuted() -> Bool {
        return audioMuted
    }

    @available(*, deprecated, message: "Use `release and `acquire` methods of corresponding MediaStreamAudioSupplier instead.")
    public func setAudioMuted(_ audioMuted: Bool) {
        self.audioMuted = audioMuted
        if (audioTrack != nil) {
            audioTrack.isEnabled = !audioMuted
        }
    }

    @available(*, deprecated, message: "The corresponding MediaStreamVideoSupplier should control video of the media stream instead.")
    public func isVideoMuted() -> Bool {
        return videoMuted
    }

    @available(*, deprecated, message: "Use `release and `acquire` methods of corresponding MediaStreamVideoSupplier instead.")
    public func setVideoMuted(_ videoMuted: Bool) {
        self.videoMuted = videoMuted
        if (videoTrack != nil) {
            videoTrack.isEnabled = !videoMuted
        }
    }

    @available(*, deprecated, message: "There is no need to close MediaStream explicitly anymore because now it is closed automatically when the last consumer stops consuming the MediaStream.")
    public func close() {}

    func onAudioTrack(_ audioTrack: RTCAudioTrack!) {
        if (self.audioTrack !== audioTrack) {
            self.audioTrack = audioTrack
            if (audioTrack != nil) {
                audioTrack.isEnabled = !audioMuted
                applyVolume()
            }
            for consumer in audioConsumers.keys {
                (consumer as! MediaStreamAudioConsumer).onAudioTrack(audioTrack)
                if (audioTrack == nil && consumer is WebRtcPublication) {
                    resetAudioStatistics()
                }
            }
        }
    }

    func onVideoTrack(_ videoTrack: RTCVideoTrack!) {
        if (self.videoTrack !== videoTrack) {
            self.videoTrack = videoTrack
            if (videoTrack != nil) {
                videoTrack.isEnabled = !videoMuted
            }
            for consumer in videoConsumers {
                (consumer as! MediaStreamVideoConsumer).onVideoTrack(videoTrack)
                if (videoTrack == nil && consumer is WebRtcPublication) {
                    resetVideoStatistics()
                }
            }
        }
    }

    func onAudioStatistics(_ reporter: AnyObject, _ audioStatistics: MediaStreamAudioStatistics) {
        if (reporter === audioSupplier as AnyObject? || audioConsumers[reporter as! AnyHashable] != nil) {
            self.audioStatistics = audioStatistics
        }
    }

    func onVideoStatistics(_ reporter: AnyObject, _ videoStatistics: MediaStreamVideoStatistics) {
        if (reporter === videoSupplier as AnyObject? || videoConsumers.contains(reporter as! AnyHashable)) {
            self.videoStatistics = videoStatistics
        }
    }

    func addAudioConsumer(_ consumer: MediaStreamAudioConsumer, _ volume: Double) {
        if (audioConsumers.updateValue(volume, forKey: consumer as! AnyHashable) == nil) {
            if (audioConsumers.count == 1 && audioSupplier != nil && mode.isStreamingAudio()) {
                audioSupplier.addAudioConsumer(self)
            } else {
                consumer.onAudioTrack(audioTrack)
            }
        }
        if (audioTrack != nil) {
            applyVolume()
        }
    }

    func removeAudioConsumer(_ consumer: MediaStreamAudioConsumer) {
        if (audioConsumers.removeValue(forKey: consumer as! AnyHashable) != nil) {
            consumer.onAudioTrack(nil)
            if (audioConsumers.count == 0 && audioSupplier != nil) {
                audioSupplier.removeAudioConsumer(self)
                if (audioSupplier is WebRtcSubscription) {
                    resetAudioStatistics()
                }
            }
        }
    }

    func addVideoConsumer(_ consumer: MediaStreamVideoConsumer) {
        if (videoConsumers.insert(consumer as! AnyHashable).inserted) {
            if (videoConsumers.count == 1 && videoSupplier != nil && mode.isStreamingVideo()) {
                videoSupplier.addVideoConsumer(self)
            } else {
                consumer.onVideoTrack(videoTrack)
                if (videoSupplier is WebRtcSubscription) {
                    resetVideoStatistics()
                }
            }
        }
    }

    func removeVideoConsumer(_ consumer: MediaStreamVideoConsumer) {
        if (videoConsumers.remove(consumer as! AnyHashable) != nil) {
            consumer.onVideoTrack(nil)
            if (videoConsumers.count == 0 && videoSupplier != nil) {
                videoSupplier.removeVideoConsumer(self)
            }
        }
    }

    private func resetAudioStatistics() {
        audioStatistics = MediaStreamAudioStatistics(0, 0, 0, 0, 0, 0,
                                                     audioStatistics.getTotalDuration(),
                                                     audioStatistics.getTotalRecoveryDuration(),
                                                     audioStatistics.getTotalSilenceDuration(),
                                                     audioStatistics.getTransports())
    }

    private func resetVideoStatistics() {
        videoStatistics = MediaStreamVideoStatistics(0, 0, 0, 0, 0, 0, 0,
                                                     videoStatistics.getTotalDuration(),
                                                     videoStatistics.getTotalRecoveryDuration(),
                                                     videoStatistics.getTotalFreezesDuration(),
                                                     videoStatistics.getTransports())
    }

    private func applyVolume() {
        var minVolume = 1.0
        for volume in audioConsumers.values {
            if (volume < minVolume) {
                minVolume = volume
            }
        }
        audioTrack.source.volume = minVolume
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }

    public static func == (lhs: MediaStream, rhs: MediaStream) -> Bool {
        return lhs === rhs
    }

}
