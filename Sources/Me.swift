import Foundation
import Promises

// Thread-Safety: any public method can be called on the main thread only
public class Me: Participant {

    override class func fromDTO(_ context: ConferenceContext, _ dto: [String: Any]) -> Me {
        return Me(context, dto["id"] as! String,
                  dto["name"] as! String,
                  ParticipantRole.fromString(dto["role"] as! String),
                  ConferenceLayout.fromString(dto["layout"] as! String),
                  ParticipantMedia(false, false),
                  ParticipantMedia(false, false))

    }

    // Thread-Safety: immutable references to thread-safe objects
    private let publication: WebRtcPublication
    private let secondaryPublication: WebRtcPublication

    private override init(_ context: ConferenceContext, _ id: String, _ name: String, _ role: ParticipantRole, _ layout: ConferenceLayout, _ media: ParticipantMedia, _ secondaryMedia: ParticipantMedia) {
        self.publication = WebRtcPublication(context, "/participants/" + id + "/media")
        self.secondaryPublication = WebRtcPublication(context, "/participants/" + id + "/secondaryMedia")
        super.init(context, id, name, role, layout, media, secondaryMedia)
    }

    @available(*, deprecated, message: "Use isStreamingVideo and isStreamingAudio methods instead")
    public override func getMedia() -> ParticipantMedia {
        return ParticipantMedia(publication.hasAudioTrack(), publication.hasVideoTrack())
    }

    public override func isStreamingAudio() -> Bool {
        return publication.hasAudioTrack()
    }

    public override func isStreamingVideo() -> Bool {
        return publication.hasVideoTrack()
    }

    public override func getMediaStream() -> MediaStream {
        return publication.getMediaStream()
    }

    @available(*, deprecated, message: "Use Me.getMediaStream() and MediaStream.setMode(MediaStreamMode) instead.")
    public override func getMediaStream(_ mode: StreamingMode) -> MediaStream {
        return publication.getMediaStream()
    }

    /**
     * Sets {@link MediaStream primary media stream} for streaming on behalf of the participant. The primary media
     * stream is intended for streaming video and voice taken from camera and microphone, respectively. If primary
     * media stream is already set, then it will replaced with the passed one. Setting `nil` stops streaming.
     *
     * - Parameter stream: The media stream for streaming on behalf of the participant as primary media stream.
     */
    public func setMediaStream(_ stream: MediaStream!) {
        publication.setMediaStream(stream)
    }

    @available(*, deprecated, message: "Use isStreamingSecondaryVideo and isStreamingSecondaryAudio methods instead")
    public override func getSecondaryMedia() -> ParticipantMedia {
        return ParticipantMedia(secondaryPublication.hasAudioTrack(), secondaryPublication.hasVideoTrack())
    }

    public override func isStreamingSecondaryAudio() -> Bool {
        return secondaryPublication.hasAudioTrack()
    }

    public override func isStreamingSecondaryVideo() -> Bool {
        return secondaryPublication.hasVideoTrack()
    }

    public override func getSecondaryMediaStream() -> MediaStream {
        return secondaryPublication.getMediaStream()
    }

    @available(*, deprecated, message: "Use Me.getSecondaryMediaStream() and MediaStream.setMode(MediaStreamMode) instead.")
    public override func getSecondaryMediaStream(_ mode: StreamingMode) -> MediaStream {
        return secondaryPublication.getMediaStream()
    }

    /**
     * Sets {@link MediaStream secondary media stream} for streaming on behalf of the participant. The secondary media
     * stream is intended for streaming an arbitrary audio/video content (e.g. for sharing a screen or window). If
     * secondary media stream is already set, then it will replaced with the passed one. Setting `nil` stops streaming.
     *
     * - Parameter stream: The media stream for streaming on behalf of the participant as secondary media stream.
     */
    public func setSecondaryMediaStream(stream: MediaStream!) {
        secondaryPublication.setMediaStream(stream)
    }

    /**
     * Sends a text message to the application.
     *
     * - Parameter message: The text of the message.
     * - Returns: The {@link CompletableFuture} that resolves when sending is completed.
     */
    @discardableResult public func sendMessageToApplication(_ message: String) -> Promise<Void> {
        let requestDTO: [String: Any] = [ "sendTo":  context.getApplicationId(), "text":  message, "persistent":  false ]
        return context.newHttpPost("/messages", requestDTO).then({ responseDTO in })
    }

    /**
     * Sends a text message to a participant.
     *
     * - Parameter message: The text of the message.
     * - Parameter participant The participant which the message should be sent to.
     * - Returns: The {@link CompletableFuture} that resolves when sending is completed.
     */
    @discardableResult public func sendMessageTo(_ message: String, _ participant: Participant) -> Promise<Void> {
        let requestDTO: [String: Any] = [ "sendTo":  participant.getId(), "text":  message, "persistent":  false ]
        return context.newHttpPost("/messages", requestDTO).then({ responseDTO in })
    }

    /**
     * Sends a text message to all in the conference, i.e. to the application and to all participants at once.
     *
     * - Parameter message: The text of the message.
     * - Returns: The {@link CompletableFuture} that resolves when sending is completed.
     */
    @discardableResult public func sendMessageToAll(_ message: String) -> Promise<Void> {
        let requestDTO: [String: Any] = [ "sendTo":  context.getConferenceId(), "text":  message, "persistent":  false ]
        return context.newHttpPost("/messages", requestDTO).then({ responseDTO in })
    }

    override func update(_ dto: [String : Any], _ fire: Bool) {
        let name = dto["name"] as! String
        if (self.name != name) {
            self.name = name
            if (fire) {
                context.fireOnParticipantNameChanged(self)
            }
        }
        let role = ParticipantRole.fromString(dto["role"] as! String)
        if (self.role != role) {
            self.role = role
            if (fire) {
                context.fireOnParticipantRoleChanged(self)
            }
        }
        let layout = ConferenceLayout.fromString(dto["layout"] as! String)
        if (self.layout != layout) {
            self.layout = layout
            if (fire) {
                context.fireOnParticipantLayoutChanged(self)
            }
        }
    }

    override func destroy() {
        publication.destroy()
        secondaryPublication.destroy()
        super.destroy()
    }

}
