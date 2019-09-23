import Foundation

public class Me: Participant {

    override class func fromJSON(_ context: ConferenceContext, _ json: [String: Any]) -> Me {
        return Me(context, json["id"] as! String,
                  json["name"] as! String,
                  ParticipantRole.fromString(json["role"] as! String),
                  ConferenceLayout.fromString(json["layout"] as! String),
                  ParticipantMedia.fromJSON(json["media"] as! [ String: Any]),
                  ParticipantMedia.fromJSON(json["secondaryMedia"] as! [ String: Any]))

    }

    // Thread-Safety: immutable references to thread-safe objects
    private let publication: WebRtcPublication
    private let secondaryPublication: WebRtcPublication

    override init(_ context: ConferenceContext, _ id: String, _ name: String, _ role: ParticipantRole, _ layout: ConferenceLayout, _ media: ParticipantMedia, _ secondaryMedia: ParticipantMedia) {
        self.publication = WebRtcPublication("/participants/" + id + "/media", context)
        self.secondaryPublication = WebRtcPublication("/participants/" + id + "/secondaryMedia", context)
        super.init(context, id, name, role, layout, media, secondaryMedia)
    }

    override func getMediaStream(_ mode: StreamingMode) -> MediaStream {
        return publication.getMediaStream()
    }

    /**
     * Sets primary {@link MediaStream} for streaming on behalf of the participant. The primary media stream is
     * intended for streaming video and voice taken from camera and microphone, respectively, which participant is
     * using at the moment. If primary media stream is already set, then it will replaced with the passed one. Setting
     * `null` stops streaming.
     *
     * - Parameter stream: The {@link MediaStream} for streaming on behalf of the participant as primary media stream.
     */
    public func setMediaStream(_ stream: MediaStream!) {
        if (stream == nil || stream.getAudioTrack() == nil && stream.getVideoTrack() == nil) {
            publication.close(true)
            media = ParticipantMedia(false, false)
        } else {
            publication.open(stream)
            media = ParticipantMedia(stream.getAudioTrack() != nil, stream.getVideoTrack() != nil)
        }
    }

    override func getSecondaryMediaStream(_ mode: StreamingMode) -> MediaStream {
        return secondaryPublication.getMediaStream()
    }

    /**
     * Sets secondary {@link MediaStream} for streaming on behalf of the participant. The secondary media stream is
     * intended for streaming an arbitrary audio/video content (e.g. for sharing a screen or window). If secondary
     * media stream is already set, then it will replaced with the passed one. Setting `null` stops streaming.
     *
     * - Parameter stream: The {@link MediaStream} for streaming on behalf of the participant as secondary media stream.
     */
    public func setSecondaryMediaStream(stream: MediaStream!) {
        if (stream == nil || stream.getAudioTrack() == nil && stream.getVideoTrack() == nil) {
            secondaryPublication.close(true)
            secondaryMedia = ParticipantMedia(false, false)
        } else {
            secondaryPublication.open(stream)
            secondaryMedia = ParticipantMedia(stream.getAudioTrack() != nil, stream.getVideoTrack() != nil)
        }
    }

    override func destroy() {
        publication.close(false)
        secondaryPublication.close(false)
        super.destroy()
    }

}
