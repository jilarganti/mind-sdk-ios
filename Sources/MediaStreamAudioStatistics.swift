import Foundation

/**
 * ***
 * MediaStreamAudioStatistics class is used for representing audio statistics of a [media
 * stream](x-source-tag://MediaStream). The statistics consists of instant and cumulative measures of the network
 * connection which is currently used for transmitting the audio. If no audio is transmitted at the moment or if the
 * media stream does not have an audio (at all or yet), the values of the cumulative measures do not change and the
 * values of the instant measures are reset to zeros, otherwise the values of all measures are updated about once a
 * second. You can always get the latest audio statistics for any media stream with a help of
 * [getAudioStatistics](x-source-tag://MediaStream.getAudioStatistics) method:
 *
 * ```
 * // We assume that microphone and camera have been already acquired
 * let myStream = MindSDK.createMediaStream(microphone, camera)
 * me.setMediaStream(myStream)
 * let myStreamAudioStatistics = myStream.getAudioStatistics()
 *
 * ...
 *
 * @IBOutlet var participantVideo: Video!
 *
 * if let participant = conference.getParticipantById("<PARTICIPANT_ID>") {
 *     let participantStream = participant.getMediaStream()
 *     participantVideo.setMediaStream(participantStream)
 *     let participantStreamAudioStatistics = participantStream.getAudioStatistics()
 * }
 *
 * ...
 *
 * @IBOutlet var conferenceVideo: Video!
 *
 * let conferenceStream = conference.getMediaStream()
 * conferenceVideo.setMediaStream(conferenceStream)
 * let conferenceStreamAudioStatistics = conferenceStream.getAudioStatistics()
 * ```
 *
 * Thread-Safety: all methods of MediaStreamAudioStatistics class can be called on any thread.
 *
 *  - Tag: MediaStreamAudioStatistics
 */
public class MediaStreamAudioStatistics: CustomStringConvertible {

    private let timestamp: Int64
    private let rtt: Int32
    private let bitrate: Int32
    private let delay: Int32
    private let losses: Int32

    private let level: Int32
    private let rate: Int32

    private let totalDuration: Int64
    private let totalRecoveryDuration: Int64
    private let totalSilenceDuration: Int64

    private let transports: [String]

    init(_ rtt: Int32, _ bitrate: Double, _ delay: Double, _ losses: Double, _ level: Int32, _ rate: Double, _ totalDuration: Int64, _ totalRecoveryDuration: Int64, _ totalSilenceDuration: Int64, _ transports: [String]) {
        self.timestamp = Int64(Date().timeIntervalSince1970 * 1000)
        self.rtt = rtt
        self.bitrate =  MediaStreamAudioStatistics.integerify(bitrate)
        self.delay = MediaStreamAudioStatistics.integerify(delay)
        self.losses = MediaStreamAudioStatistics.integerify(losses)
        self.level = level
        self.rate = MediaStreamAudioStatistics.integerify(rate)
        self.totalDuration = totalDuration
        self.totalRecoveryDuration = totalRecoveryDuration
        self.totalSilenceDuration = totalSilenceDuration
        self.transports = transports
    }

    /**
     * Returns the creation timestamp of the statistics. The creation timestamp of the statistics is the number of
     * milliseconds that have elapsed between 1 January 1970 00:00:00 UTC and the time at which the statistics was
     * created.
     *
     * - Returns: The creation timestamp of the statistics.
     *
     * - Tag: MediaStreamAudioStatistics.getTimestamp
     */
    public func getTimestamp() -> Int64 {
        return timestamp
    }

    /**
     * Returns the instant round-trip time of the audio transmission. The instant round-trip time of the audio
     * transmission is an average sum of transmission delays (in milliseconds) of the network connection in both
     * directions (from the Android device to Mind API and vice versa) during the latest observed second.
     *
     * - Returns: The instant round-trip time of the audio transmission.
     *
     * - Tag: MediaStreamAudioStatistics.getRtt
     */
    public func getRtt() -> Int32 {
        return rtt
    }

    /**
     * Returns the instant bitrate of the audio transmission. The instant bitrate of the audio transmission is a size
     * (in bits) of all audio packets that have been transmitted over the network connection during the latest observed
     * second.
     *
     * - Returns: The instant bitrate of the audio transmission.
     *
     * - Tag: MediaStreamAudioStatistics.getBitrate
     */
    public func getBitrate() -> Int32 {
        return bitrate
    }

    /**
     * Returns the instant delay of the audio transmission. The instant delay of the audio transmission is an average
     * number of milliseconds that audio samples have spent buffered locally (on the Android device) during the latest
     * observed second before (in case of sending a local media stream) or after (in case of receiving a remote media
     * stream) being transmitted over the network connection.
     *
     * - Returns: The instant delay of the audio transmission.
     *
     * - Tag: MediaStreamAudioStatistics.getDelay
     */
    public func getDelay() -> Int32 {
        return delay
    }

    /**
     * Returns the instant loss rate of the audio transmission. The instant loss rate of the audio transmission is an
     * percentage (i.e. an integer between 0 and 100 inclusively) of audio packets that have been sent over the network
     * connection during the latest observed second but have not been received (i.e. have been lost).
     *
     * - Returns: The instant loss rate of the audio transmission.
     *
     * - Tag: MediaStreamAudioStatistics.getLosses
     */
    public func getLosses() -> Int32 {
        return losses
    }

    /**
     * Returns the instant volume level of the audio transmission. The instant volume level of the audio transmission
     * is an average volume of samples that have been transmitted over the network connection during the latest
     * observed second. The volume is an integer between 0 and 100 inclusively, where 0 represents silence, 100
     * represents 0 dBov (maximum volume), and 50 represents approximately 6 dB of sound pressure level change in the
     * sound pressure level from 0 dBov.
     *
     * - Returns: The instant volume level of the audio transmission.
     *
     * - Tag: MediaStreamAudioStatistics.getLevel
     */
    public func getLevel() -> Int32 {
        return level
    }

    /**
     * Returns the instant sample rate of the audio transmission. The instant sample rate of the audio transmission is
     * a number of audio samples that have been successfully transmitted over the network connection during the latest
     * observed second.
     *
     * - Returns: The instant sample rate of the audio transmission.
     *
     * - Tag: MediaStreamAudioStatistics.getRate
     */
    public func getRate() -> Int32 {
        return rate
    }

    /**
     * Returns the total duration of the audio transmission. The total duration of the audio transmission is a total
     * number of milliseconds during which the audio has been (or should have been) transmitted over the network
     * connection. It also includes the [total duration of forced silence during the audio
     * transmission](x-source-tag://MediaStreamAudioStatistics.getTotalSilenceDuration).
     *
     * - Returns: The total duration of the audio transmission.
     *
     * - Tag: MediaStreamAudioStatistics.getTotalDuration
     */
    public func getTotalDuration() -> Int64 {
        return totalDuration
    }

    /**
     * Returns the total recovery duration of the audio transmission. The total recovery duration of the audio
     * transmission is a number of milliseconds that have been spent on recovering the network connection which is used
     * for transmitting the audio.
     *
     * - Returns: The total recovery duration of the audio transmission.
     *
     * - Tag: MediaStreamAudioStatistics.getTotalRecoveryDuration
     */
    public func getTotalRecoveryDuration() -> Int64 {
        return totalRecoveryDuration
    }

    /**
     * Returns the total duration of forced silence during the audio transmission. The total duration of forced silence
     * during the audio transmission is a total number of milliseconds during which the audio should have been
     * transmitted but could not because of network congestion or microphone malfunction. It also includes the [total
     * recovery duration of the audio transmission](x-source-tag://MediaStreamAudioStatistics.getTotalRecoveryDuration).
     *
     * - Returns: The total duration of forced silence during the audio transmission.
     *
     * - Tag: MediaStreamAudioStatistics.getTotalSilenceDuration
     */
    public func getTotalSilenceDuration() -> Int64 {
        return totalSilenceDuration
    }

    /**
     * Returns the list of all used transports for the audio transmission. A transport for the audio transmission is a
     * string which describes one of the network connections that have been used for transmitting the audio over the
     * network. The string includes a protocol and network addresses of the client and the server. The list is sorted
     * from the newest to the oldest transport, thereby, the currently used transport is always in the beginning of the
     * list.
     *
     * - Returns: The list of all used transports for the audio transmission.
     *
     * - Tag: MediaStreamAudioStatistics.getTransports
     */
    public func getTransports() -> [String] {
        return transports
    }

    public var description: String {
        return """
               {
                 timestamp: \(timestamp),
                 rtt: \(rtt)ms,
                 bitrate: \(bitrate / 1024)kbit/s,
                 delay: \(delay)ms,
                 losses: \(losses)%,
                 level: \(level)%,
                 rate: \(rate)sps,
                 totalDuration: \(totalDuration / 1000)s,
                 totalRecoveryDuration: \(Double(totalRecoveryDuration) / 1000.0)s,
                 totalSilenceDuration: \(Double(totalSilenceDuration) / 1000.0)s,
                 transports: \(transports)
               }
               """.replacingOccurrences(of: "\"", with: "")

    }

    private static func integerify(_ value: Double) -> Int32 {
        return value.isNaN || value.isInfinite ? 0 : Int32(value)
    }

}
