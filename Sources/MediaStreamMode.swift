@available(*, deprecated)
public enum MediaStreamMode: String {

    case AUDIO_AND_VIDEO = "audio_and_video"
    case AUDIO_ONLY = "audio_only"
    case VIDEO_ONLY = "video_only"
    case NONE = "none"

    @available(*, deprecated)
    public static func of(_ streamingAudio: Bool, _ streamingVideo: Bool) -> MediaStreamMode {
        return streamingAudio && streamingVideo ? AUDIO_AND_VIDEO :
               streamingAudio ? AUDIO_ONLY :
               streamingVideo ? VIDEO_ONLY : NONE
    }

    @available(*, deprecated)
    public func isStreamingAudio() -> Bool {
        return self == MediaStreamMode.AUDIO_AND_VIDEO || self == MediaStreamMode.AUDIO_ONLY
    }

    @available(*, deprecated)
    public func isStreamingVideo() -> Bool {
        return self == MediaStreamMode.AUDIO_AND_VIDEO || self == MediaStreamMode.VIDEO_ONLY
    }

}

