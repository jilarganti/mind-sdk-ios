@available(*, deprecated, message: "Is not in use any more.")
public class StreamingMode: Equatable {

    @available(*, deprecated, message: "Is not in use any more.")
    public static let AUDIO_ONLY: StreamingMode = StreamingMode(false, true)

    @available(*, deprecated, message: "Is not in use any more.")
    public static let VIDEO_ONLY: StreamingMode = StreamingMode(true, false)

    @available(*, deprecated, message: "Is not in use any more.")
    public static let VIDEO_AND_AUDIO: StreamingMode = StreamingMode(true, true)

    private let video: Bool
    private let audio: Bool

    @available(*, deprecated, message: "Is not in use any more.")
    public init(_ video: Bool, _ audio: Bool) {
        self.video = video
        self.audio = audio
    }

    @available(*, deprecated, message: "Is not in use any more.")
    public func isVideo() -> Bool {
        return video
    }

    @available(*, deprecated, message: "Is not in use any more.")
    public func isAudio() -> Bool {
        return audio
    }

    public static func == (lhs: StreamingMode, rhs: StreamingMode) -> Bool {
        return lhs.audio == rhs.audio && lhs.video == rhs.video
    }

}
