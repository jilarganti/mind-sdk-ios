import Foundation
import Promises

// Thread-Safety: any public method can be called on the main thread only
public class Participant {

    class func fromDTO(_ context: ConferenceContext, _ dto: [String: Any]) -> Participant {
        return Participant(context, dto["id"] as! String,
                           dto["name"] as! String,
                           ParticipantRole.fromString(dto["role"] as! String),
                           ConferenceLayout.fromString(dto["layout"] as! String),
                           ParticipantMedia.fromDTO(dto["media"] as! [ String: Any]),
                           ParticipantMedia.fromDTO(dto["secondaryMedia"] as! [ String: Any]))
    }

    // Thread-Safety: immutable references to thread-safe objects
    let context: ConferenceContext
    private let subscription: WebRtcSubscription
    private let mediaStream: MediaStream
    private let secondarySubscription: WebRtcSubscription
    private let secondaryMediaStream: MediaStream

    // Thread-Safety: accessed only on the main thread
    private let id: String
    private var name: String
    private var role: ParticipantRole
    private var layout: ConferenceLayout
    private var media: ParticipantMedia
    private var secondaryMedia: ParticipantMedia

    init(_ context: ConferenceContext, _ id: String, _ name: String, _ role: ParticipantRole, _ layout: ConferenceLayout, _ media: ParticipantMedia, _ secondaryMedia: ParticipantMedia) {
        self.context = context
        self.id = id
        self.name = name
        self.role = role
        self.layout = layout
        self.media = media
        self.subscription = WebRtcSubscription(context, "/participants/" + id + "/media")
        self.subscription.setConstraints(media.isAudio(), media.isVideo())
        self.mediaStream = MindSDK.createMediaStream(subscription, subscription)
        self.secondaryMedia = secondaryMedia
        self.secondarySubscription = WebRtcSubscription(context, "/participants/" + id + "/secondaryMedia")
        self.secondarySubscription.setConstraints(secondaryMedia.isAudio(), secondaryMedia.isVideo())
        self.secondaryMediaStream = MindSDK.createMediaStream(secondarySubscription, secondarySubscription)
    }

    public func getId() -> String {
        return id
    }

    public func getName() -> String {
        return name
    }

    @discardableResult public func setName(_ name: String) -> Promise<Void> {
        let requestDTO = [ "name":  name ]
        return context.newHttpPatch("/participants/" + self.id, requestDTO).then({ responseDTO in
            self.name = name
        })
    }

    public func getRole() -> ParticipantRole {
        return role
    }

    @discardableResult public func setRole(_ role: ParticipantRole) -> Promise<Void> {
        let requestDTO = [ "role":  role.rawValue ]
        return context.newHttpPatch("/participants/" + self.id, requestDTO).then({ responseDTO in
            self.role = role
        })
    }

    public func getLayout() -> ConferenceLayout {
        return layout
    }

    @discardableResult public func setLayout(_ layout: ConferenceLayout) -> Promise<Void> {
        let requestDTO = [ "layout":  layout.rawValue ]
        return context.newHttpPatch("/participants/" + self.id, requestDTO).then({ responseDTO in
            self.layout = layout
        })
    }

    @available(*, deprecated, message: "Use isStreamingVideo and isStreamingAudio methods instead")
    public func getMedia() -> ParticipantMedia {
        return media
    }

    /**
     * Checks whether the participant is at the moment streaming primary video (i.e. video taken from his camera). If
     * both this method and {@link Participant#isStreamingAudio()}  return `false` then the participant is not at the
     * moment streaming primary media stream to the conference at all.
     *
     * - Returns: The boolean value which indicates whether the participant is streaming primary media stream with
     *            video or not.
     */
    public func isStreamingVideo() -> Bool {
        return media.isVideo()
    }

    /**
     * Checks whether the participant is at the moment streaming primary audio (i.e. audio taken from his microphone).
     * If both this method and {@link Participant#isStreamingVideo()} return `false` then the participant is not at the
     * moment streaming primary media stream to the conference at all.
     *
     * - Returns: The boolean value which indicates whether the participant is streaming primary media stream with
     *            audio or not.
     */
    public func isStreamingAudio() -> Bool {
        return media.isAudio()
    }

    /**
     * Returns {@link MediaStream primary media stream} of the participant. The primary media stream is intended to be
     * used for streaming participant's video taken from his camera and participant's voice taken from his microphone.
     * The returned stream can be played with a help of {@link Video video view}. The primary media stream is available
     * at any time, even if the participant is not streaming neither primary video nor primary audio at the moment.
     *
     * - Returns: The primary media stream of the participant.
     */
    public func getMediaStream() -> MediaStream {
        return mediaStream
    }

    @available(*, deprecated, message: "Use Me.getMediaStream() instead.")
    public func getMediaStream(_ mode: StreamingMode) -> MediaStream {
        mediaStream.setMode(MediaStreamMode.of(mode.isAudio(), mode.isVideo()))
        return mediaStream
    }

    @available(*, deprecated, message: "Use isStreamingSecondaryVideo and isStreamingSecondaryAudio methods instead")
    public func getSecondaryMedia() -> ParticipantMedia {
        return secondaryMedia
    }

    /**
     * Checks whether the participant is at the moment streaming secondary video (i.e. an arbitrary content with video).
     * If both this method and {@link Participant#isStreamingSecondaryAudio()} return `false` then the participant is
     * not at the moment streaming secondary media stream to the conference at all.
     *
     * - Returns: The boolean value which indicates whether the participant is streaming secondary media stream
     *            with video or not.
     */
    public func isStreamingSecondaryVideo() -> Bool {
        return secondaryMedia.isVideo()
    }

    /**
     * Checks whether the participant is at the moment streaming secondary audio (i.e. an arbitrary content with audio).
     * If both this method and {@link Participant#isStreamingSecondaryVideo()} return `false` then the participant is
     * not at the moment streaming secondary media stream to the conference at all.
     *
     * - Returns: The boolean value which indicates whether the participant is streaming secondary media stream
     *            with audio or not.
     */
    public func isStreamingSecondaryAudio() -> Bool {
        return secondaryMedia.isAudio()
    }

    /**
     * Returns {@link MediaStream secondary media stream} of the participant. The secondary media stream is intended be
     * used for streaming an arbitrary audio/video content, e.g. for sharing a screen of participant's computer. The
     * returned stream can be played with a help of {@link Video video view}. The secondary media stream is available
     * at any time, even if the participant is not streaming neither secondary video nor secondary audio at the moment.
     *
     * - Returns: The secondary media stream of the participant.
     */
    public func getSecondaryMediaStream() -> MediaStream {
        return secondaryMediaStream
    }

    @available(*, deprecated, message: "Use Me.getSecondaryMediaStream() instead.")
    public func getSecondaryMediaStream(_ mode: StreamingMode) -> MediaStream {
        secondaryMediaStream.setMode(MediaStreamMode.of(mode.isAudio(), mode.isVideo()))
        return secondaryMediaStream
    }

    func update(_ dto: [String: Any], _ fire: Bool) {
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
        let media = ParticipantMedia.fromDTO(dto["media"] as! [String: Any])
        if (self.media != media) {
            self.media = media
            self.subscription.setConstraints(media.isAudio(), media.isVideo())
            if (fire) {
                context.fireOnParticipantMediaChanged(self)
            }
        }
        let secondaryMedia: ParticipantMedia = ParticipantMedia.fromDTO(dto["secondaryMedia"] as! [String: Any])
        if (self.secondaryMedia != secondaryMedia) {
            self.secondaryMedia = secondaryMedia
            self.secondarySubscription.setConstraints(secondaryMedia.isAudio(), secondaryMedia.isVideo())
            if (fire) {
                context.fireOnParticipantSecondaryMediaChanged(self)
            }
        }
    }

    func destroy() {
        subscription.destroy()
        secondarySubscription.destroy()
    }

}
