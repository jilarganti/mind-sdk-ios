/**
 * MediaStreamMode is used to {@link MediaStream#setMode(MediaStreamMode) determine} a set of tracks which {@link
 * MediaStream media stream} should transmit to its consumers. The mode can be used to disable and enable video- or/and
 * audio-track of the stream, but it can not be used to force the stream to transmit the track which the stream has
 * never had.
 */
public enum MediaStreamMode: String {

    case AUDIO_AND_VIDEO = "audio_and_video"
    case AUDIO_ONLY = "audio_only"
    case VIDEO_ONLY = "video_only"
    case NONE = "none"

    public static func of(_ streamingAudio: Bool, _ streamingVideo: Bool) -> MediaStreamMode {
        return streamingAudio && streamingVideo ? AUDIO_AND_VIDEO :
               streamingAudio ? AUDIO_ONLY :
               streamingVideo ? VIDEO_ONLY : NONE
    }

    public func isStreamingAudio() -> Bool {
        return self == MediaStreamMode.AUDIO_AND_VIDEO || self == MediaStreamMode.AUDIO_ONLY
    }

    public func isStreamingVideo() -> Bool {
        return self == MediaStreamMode.AUDIO_AND_VIDEO || self == MediaStreamMode.VIDEO_ONLY
    }

}

