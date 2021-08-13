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

    private var audioConsumers = [AnyHashable: Double]()
    private var videoConsumers = Set<AnyHashable>()

    private let label: String
    private var audioSupplier: MediaStreamAudioSupplier!
    private var videoSupplier: MediaStreamVideoSupplier!

    private var audioStatistics: MediaStreamAudioStatistics
    private var videoStatistics: MediaStreamVideoStatistics

    private var audioBuffer: MediaStreamAudioBuffer!
    private var videoBuffer: MediaStreamVideoBuffer!

    private var maxVideoBitrate: Int32

    init(_ label: String, _ audioSupplier: MediaStreamAudioSupplier!, _ videoSupplier: MediaStreamVideoSupplier!) {
        self.label = label
        self.audioSupplier = audioSupplier
        self.videoSupplier = videoSupplier
        self.audioStatistics = MediaStreamAudioStatistics(0, 0, 0, 0, 0, 0, 0, 0, 0, [])
        self.videoStatistics = MediaStreamVideoStatistics(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, [])
        self.audioBuffer = nil
        self.videoBuffer = nil
        self.maxVideoBitrate = Int32.max
    }

    /**
     * Returns the current maximum video bitrate of the media stream. The maximum video bitrate of the media stream is
     * a number of bits which each second of stream's video should not exceed while being transmitting over the network.
     *
     * - Returns: The current maximum video bitrate of the media stream.
     *
     * - Tag: MediaStream.getMaxVideoBitrate
     */
    public func getMaxVideoBitrate() -> Int32 {
        return maxVideoBitrate
    }

    /**
     * Sets the maximum video bitrate of the media stream. The maximum video bitrate of the media stream is a number of
     * bits which each second of stream's video should not exceed while being transmitting over the network. This
     * method can be used for limiting the maximum video bitrate of any media stream, but the limiting effect depends
     * on the type of the media stream: setting the maximum video bitrate for a local media stream (the video of which
     * usually consist of multiple encodings) leads to filtering out (from the transmission) all the encodings which do
     * not fit into the limit (starting from the most voluminous one); setting the maximum video bitrate for a remote
     * media stream (the video of which always consists of only one encoding) leads to decreasing the maximum quality
     * of the transmitted video to make it fit into the limit. Though, this method cannot be used for stopping the
     * transmission of the stream's video completely — if the limit cannot be satisfied, the video in least voluminous
     * encoding (in case of local stream) or with the poorest quality (in case of remote stream) will be transmitted
     * anyway. By default the maximum video bitrate of any media stream is unlimited.
     *
     * - Parameter maxVideoBitrate: The maximum video bitrate of the media stream.
     *
     * - Tag: MediaStream.setMaxVideoBitrate
     */
    public func setMaxVideoBitrate(_ maxVideoBitrate: Int32) {
        if (maxVideoBitrate <= 0) {
            preconditionFailure("Can't change max video bitrate to `\(maxVideoBitrate)`")
        }
        if (self.maxVideoBitrate != maxVideoBitrate) {
            self.maxVideoBitrate = maxVideoBitrate
            if (videoConsumers.count > 0 && videoSupplier != nil) {
                videoSupplier.addVideoConsumer(self)
            }
        }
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

    func getLabel() -> String {
        return label
    }

    func hasAudioSupplier() -> Bool {
        return audioSupplier != nil
    }

    func setAudioSupplier(_ audioSupplier: MediaStreamAudioSupplier!) {
        if (self.audioSupplier !== audioSupplier) {
            if (audioConsumers.count > 0) {
                if (self.audioSupplier != nil) {
                    let oldAudioSupplier = self.audioSupplier!
                    self.audioSupplier = nil
                    oldAudioSupplier.removeAudioConsumer(self)
                }
                self.audioSupplier = audioSupplier
                if (audioSupplier != nil) {
                    audioSupplier.addAudioConsumer(self)
                }
            } else {
                self.audioSupplier = audioSupplier
            }
        }
    }

    func hasVideoSupplier() -> Bool {
        return videoSupplier != nil
    }

    func setVideoSupplier(_ videoSupplier: MediaStreamVideoSupplier!) {
        if (self.videoSupplier !== videoSupplier) {
            if (videoConsumers.count > 0) {
                if (self.videoSupplier != nil) {
                    let oldVideoSupplier = self.videoSupplier!
                    self.videoSupplier = nil
                    oldVideoSupplier.removeVideoConsumer(self)
                }
                self.videoSupplier = videoSupplier
                if (videoSupplier != nil) {
                    videoSupplier.addVideoConsumer(self)
                }
            } else {
                self.videoSupplier = videoSupplier
            }
        }
    }

    func onAudioBuffer(_ audioBuffer: MediaStreamAudioBuffer!) {
        if (self.audioBuffer !== audioBuffer) {
            self.audioBuffer = audioBuffer
            if (audioBuffer != nil) {
                applyVolume()
            }
            for consumer in audioConsumers.keys {
                (consumer as! MediaStreamAudioConsumer).onAudioBuffer(audioBuffer, self)
                if (audioBuffer == nil && consumer is WebRtcConnection) {
                    resetAudioStatistics()
                }
            }
        }
    }

    func onVideoBuffer(_ videoBuffer: MediaStreamVideoBuffer!) {
        if (self.videoBuffer !== videoBuffer) {
            self.videoBuffer = videoBuffer
            for consumer in videoConsumers {
                (consumer as! MediaStreamVideoConsumer).onVideoBuffer(videoBuffer, self)
                if (videoBuffer == nil && consumer is WebRtcConnection) {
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

    func hasAudioConsumers() -> Bool {
        return audioConsumers.count > 0
    }

    func addAudioConsumer(_ consumer: MediaStreamAudioConsumer, _ volume: Double) {
        if (audioConsumers.updateValue(volume, forKey: consumer as! AnyHashable) == nil) {
            if (audioConsumers.count == 1 && audioSupplier != nil) {
                audioSupplier.addAudioConsumer(self)
            } else {
                consumer.onAudioBuffer(audioBuffer, self)
            }
        }
        if (audioBuffer != nil) {
            applyVolume()
        }
    }

    func removeAudioConsumer(_ consumer: MediaStreamAudioConsumer) {
        if (audioConsumers.removeValue(forKey: consumer as! AnyHashable) != nil) {
            consumer.onAudioBuffer(nil, self)
            if (audioConsumers.count == 0 && audioSupplier != nil) {
                audioSupplier.removeAudioConsumer(self)
                if (audioSupplier is WebRtcSubscription) {
                    resetAudioStatistics()
                }
            }
        }
    }

    func hasVideoConsumers() -> Bool {
        return videoConsumers.count > 0
    }

    func addVideoConsumer(_ consumer: MediaStreamVideoConsumer) {
        if (videoConsumers.insert(consumer as! AnyHashable).inserted) {
            if (videoConsumers.count == 1 && videoSupplier != nil) {
                videoSupplier.addVideoConsumer(self)
            } else {
                consumer.onVideoBuffer(videoBuffer, self)
                if (videoSupplier is WebRtcSubscription) {
                    resetVideoStatistics()
                }
            }
        }
    }

    func removeVideoConsumer(_ consumer: MediaStreamVideoConsumer) {
        if (videoConsumers.remove(consumer as! AnyHashable) != nil) {
            consumer.onVideoBuffer(nil, self)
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
        audioBuffer.getTrack().source.volume = minVolume
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }

    public static func == (lhs: MediaStream, rhs: MediaStream) -> Bool {
        return lhs === rhs
    }

}
