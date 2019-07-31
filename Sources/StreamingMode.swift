/**
 * StreamingMode enumerates all available modes that the local participant can use to receive media streams of the
 * conference and remote participants. There are three streaming mode: `VIDEO_AND_AUDIO`, `VIDEO_ONLY` and `AUDIO_ONLY`.
 */
public class StreamingMode: Equatable {

    /**
     * The `AUDIO_ONLY` streaming mode assumes that the local participant will receive `MediaStream` of the conference
     * or remote participant without video track.
     */
    public static let AUDIO_ONLY: StreamingMode = StreamingMode(false, true)

    /**
     * The `VIDEO_ONLY` streaming mode assumes that the local participant will receive `MediaStream` of the conference
     * or remote participant without audio track.
     */
    public static let VIDEO_ONLY: StreamingMode = StreamingMode(true, false)

    /**
     * The `VIDEO_AND_AUDIO` streaming mode assumes that the local participant want to receive `MediaStream` of the
     * conference or remote participant with audio and video tracks.
     */
    public static let VIDEO_AND_AUDIO: StreamingMode = StreamingMode(true, true)

    private let video: Bool
    private let audio: Bool

    public init(_ video: Bool, _ audio: Bool) {
        self.video = video;
        self.audio = audio;
    }

    public func isVideo() -> Bool {
        return video;
    }

    public func isAudio() -> Bool {
        return audio;
    }

    public static func == (lhs: StreamingMode, rhs: StreamingMode) -> Bool {
        return lhs.audio == rhs.audio && lhs.video == rhs.video
    }

}
