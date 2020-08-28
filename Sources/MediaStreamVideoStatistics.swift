import Foundation

/**
 * ***
 * MediaStreamVideoStatistics class is used for representing video statistics of a [media
 * stream](x-source-tag://MediaStream). The statistics consists of instant and cumulative measures of the network
 * connection which is currently used for transmitting the video. If no video is transmitted at the moment or if the
 * media stream does not have a video (at all or yet), the values of the cumulative measures do not change and the
 * values of the instant measures are reset to zeros, otherwise the values of all measures are updated about once a
 * second. You can always get the latest video statistics for any media stream with a help of
 * [getVideoStatistics](x-source-tag://MediaStream.getVideoStatistics) method:
 *
 * ```
 * // We assume that microphone and camera have been already acquired
 * let myStream = MindSDK.createMediaStream(microphone, camera)
 * me.setMediaStream(myStream)
 * let myStreamVideoStatistics = myStream.getVideoStatistics()
 *
 * ...
 *
 * @IBOutlet var participantVideo: Video!
 *
 * if let participant = conference.getParticipantById("<PARTICIPANT_ID>") {
 *     let participantStream = participant.getMediaStream()
 *     participantVideo.setMediaStream(participantStream)
 *     let participantStreamVideoStatistics = participantStream.getVideoStatistics()
 * }
 *
 * ...
 *
 * @IBOutlet var conferenceVideo: Video!
 *
 * let conferenceStream = conference.getMediaStream()
 * conferenceVideo.setMediaStream(conferenceStream)
 * let conferenceStreamVideoStatistics = conferenceStream.getVideoStatistics()
 * ```
 *
 * Thread-Safety: all methods of MediaStreamVideoStatistics class can be called on any thread.
 *
 *  - Tag: MediaStreamVideoStatistics
 */
public class MediaStreamVideoStatistics: CustomStringConvertible {

    private let timestamp: Int64
    private let rtt: Int32
    private let bitrate: Int32
    private let delay: Int32
    private let losses: Int32

    private let width: Int32
    private let height: Int32
    private let rate: Int32

    private let totalDuration: Int64
    private let totalRecoveryDuration: Int64
    private let totalFreezesDuration: Int64

    private let transports: [String]

    init(_ rtt: Int32, _ bitrate: Double, _ delay: Double, _ losses: Double, _ width: Int32, _ height: Int32, _ rate: Double, _ totalDuration: Int64, _ totalRecoveryDuration: Int64, _ totalFreezesDuration: Int64, _ transports: [String]) {
        self.timestamp = Int64(Date().timeIntervalSince1970 * 1000)
        self.rtt = rtt
        self.bitrate = MediaStreamVideoStatistics.integerify(bitrate)
        self.delay = MediaStreamVideoStatistics.integerify(delay)
        self.losses = MediaStreamVideoStatistics.integerify(losses)
        self.width = width
        self.height = height
        self.rate = MediaStreamVideoStatistics.integerify(rate)
        self.totalDuration = totalDuration
        self.totalRecoveryDuration = totalRecoveryDuration
        self.totalFreezesDuration = totalFreezesDuration
        self.transports = transports
    }

    /**
     * Returns the creation timestamp of the statistics. The creation timestamp of the statistics is the number of
     * milliseconds that have elapsed between 1 January 1970 00:00:00 UTC and the time at which the statistics was
     * created.
     *
     * - Returns: The creation timestamp of the statistics.
     *
     * - Tag: MediaStreamVideoStatistics.getTimestamp
     */
    public func getTimestamp() -> Int64 {
        return timestamp
    }

    /**
     * Returns the instant round-trip time of the video transmission. The instant round-trip time of the video
     * transmission is an average sum of transmission delays (in milliseconds) of the network connection in both
     * directions (from the Android device to Mind API and vice versa) during the latest observed second.
     *
     * - Returns: The instant round-trip time of the video transmission.
     *
     * - Tag: MediaStreamVideoStatistics.getRtt
     */
    public func getRtt() -> Int32 {
        return rtt
    }

    /**
     * Returns the instant bitrate of the video transmission. The instant bitrate of the video transmission is a size
     * (in bits) of all video packets that have been transmitted over the network connection during the latest observed
     * second.
     *
     * - Returns: The instant bitrate of the video transmission.
     *
     * - Tag: MediaStreamVideoStatistics.getBitrate
     */
    public func getBitrate() -> Int32 {
        return bitrate
    }

    /**
     * Returns the instant delay of the video transmission. The instant delay of the video transmission is an average
     * number of milliseconds that video frames have spent buffered locally (on the Android device) during the latest
     * observed second before (in case of sending a local media stream) or after (in case of receiving a remote media
     * stream) being transmitted over the network connection.
     *
     * - Returns: The instant delay of the video transmission.
     *
     * - Tag: MediaStreamVideoStatistics.getDelay
     */
    public func getDelay() -> Int32 {
        return delay
    }

    /**
     * Returns the instant loss rate of the video transmission. The instant loss rate of the video transmission is an
     * percentage (i.e. an integer between 0 and 100 inclusively) of video packets that have been sent over the network
     * connection during the latest observed second but have not been received (i.e. have been lost).
     *
     * - Returns: The instant loss rate of the video transmission.
     *
     * - Tag: MediaStreamVideoStatistics.getLosses
     */
    public func getLosses() -> Int32 {
        return losses
    }

    /**
     * Returns the instant frame width of the video transmission. The instant frame width of the video transmission is
     * a width (in pixels) of the last frame that have been successfully transmitted over the network connection during
     * the latest observed second.
     *
     * - Returns: The instant frame width of the video transmission.
     *
     * - Tag: MediaStreamVideoStatistics.getWidth
     */
    public func getWidth() -> Int32 {
        return width
    }

    /**
     * Returns the instant frame height of the video transmission. The instant frame height of the video transmission
     * is a height (in pixels) of the last frame that have been successfully transmitted over the network connection
     * during the latest observed second.
     *
     * - Returns: The instant frame height of the video transmission.
     *
     * - Tag: MediaStreamVideoStatistics.getHeight
     */
    public func getHeight() -> Int32 {
        return height
    }

    /**
     * Returns the instant frame rate of the video transmission. The instant frame rate of the video transmission is
     * a number of video frames that have been successfully transmitted over the network connection during the latest
     * observed second.
     *
     * - Returns: The instant frame rate of the video transmission.
     *
     * - Tag: MediaStreamVideoStatistics.getRate
     */
    public func getRate() -> Int32 {
        return rate
    }

    /**
     * Returns the total duration of the video transmission. The total duration of the video transmission is a total
     * number of milliseconds during which the video has been (or should have been) transmitted over the network
     * connection. It also includes the [total duration of forced freezes during the video
     * transmission](x-source-tag://MediaStreamVideoStatistics.getTotalFreezesDuration).
     *
     * - Returns: The total duration of the video transmission.
     *
     * - Tag: MediaStreamVideoStatistics.getTotalDuration
     */
    public func getTotalDuration() -> Int64 {
        return totalDuration
    }

    /**
     * Returns the total recovery duration of the video transmission. The total recovery duration of the video
     * transmission is a number of milliseconds that have been spent on recovering the network connection which is used
     * for transmitting the video.
     *
     * - Returns: The total recovery duration of the video transmission.
     *
     * - Tag: MediaStreamVideoStatistics.getTotalRecoveryDuration
     */
    public func getTotalRecoveryDuration() -> Int64 {
        return totalRecoveryDuration
    }

    /**
     * Returns the total duration of forced freezes during the video transmission. The total duration of forced freezes
     * during the video transmission is a total number of milliseconds during which the video should have been
     * transmitted but could not because of network congestion or camera malfunction. It also includes the [total
     * recovery duration of the video transmission](x-source-tag://MediaStreamVideoStatistics.getTotalRecoveryDuration).
     *
     * - Returns: The total duration of forced freezes during the video transmission.
     *
     * - Tag: MediaStreamVideoStatistics.getTotalFreezesDuration
     */
    public func getTotalFreezesDuration() -> Int64 {
        return totalFreezesDuration
    }

    /**
     * Returns the list of all used transports for the video transmission. A transport for the video transmission is a
     * string which describes one of the network connections that have been used for transmitting the video over the
     * network. The string includes a protocol and network addresses of the client and the server. The list is sorted
     * from the newest to the oldest transport, thereby, the currently used transport is always in the beginning of the
     * list.
     *
     * - Returns: The list of all used transports for the video transmission.
     *
     * - Tag: MediaStreamVideoStatistics.getTransports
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
                 width: \(width)px,
                 height: \(height)px,
                 rate: \(rate)fps,
                 totalDuration: \(totalDuration / 1000)s,
                 totalRecoveryDuration: \(Double(totalRecoveryDuration) / 1000.0)s,
                 totalFreezesDuration: \(Double(totalFreezesDuration) / 1000.0)s,
                 transports: \(transports)
               }
               """.replacingOccurrences(of: "\"", with: "")
    }

    private static func integerify(_ value: Double) -> Int32 {
        return value.isNaN || value.isInfinite ? 0 : Int32(value)
    }

}
