import Foundation
import Promises

/**
 * ***
 * Participant class is used for representing remote participants (each instance represents a single remote
 * participants). The participant on behalf of whom web-application is participating in the conference (aka the local
 * participant) is represented with [Me](x-source-tag://Me) class. You can get representations of all remote
 * participants and a representation of a specific remote participant with
 * [getParticipants](x-source-tag://Conference.getParticipants) and
 * [getParticipantById](x-source-tag://Conference.getParticipantById) methods of
 * [Conference](x-source-tag://Conference) class, respectively. Participant class contains methods for getting and
 * setting parameters of the remote participant and for getting its primary and secondary media streams:
 *
 * ```
 * let participant = conference.getParticipantById("<PARTICIPANT_ID>")
 *
 * let primaryVideo = Video(frame: CGRect(x: 0, y: 0, width: 320, height: 180))
 * let primaryStream = participant.getMediaStream()
 * primaryVideo.setMediaStream(primaryStream)
 * addSubview(primaryVideo)
 *
 * let secondaryVideo = Video(frame: CGRect(x: 0, y: 0, width: 320, height: 180))
 * let secondaryStream = participant.getSecondaryMediaStream()
 * secondaryVideo.setMediaStream(secondaryStream)
 * addSubview(secondaryVideo)
 * ```
 *
 * Thread-Safety: all methods of Participant class can be called on the main thread only. Calling these methods on
 * another thread will result in an `Error` or undefined behavior.
 *
 * - Tag: Participant
 */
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
    var name: String
    var role: ParticipantRole
    var layout: ConferenceLayout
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
        self.mediaStream = MediaStream(subscription, subscription)
        self.secondaryMedia = secondaryMedia
        self.secondarySubscription = WebRtcSubscription(context, "/participants/" + id + "/secondaryMedia")
        self.secondarySubscription.setConstraints(secondaryMedia.isAudio(), secondaryMedia.isVideo())
        self.secondaryMediaStream = MediaStream(secondarySubscription, secondarySubscription)
    }

    /**
     * Return the ID of the remote participant. The ID is unique and never changes.
     *
     * - Returns: The ID of the remote participant.
     *
     * - Tag: Participant.getId
     */
    public func getId() -> String {
        return id
    }

    /**
     * Returns the current name of the remote participant. The name of the remote participant can be shown above his
     * video in the conference media stream and recording.
     *
     * - Returns: The current name of the remote participant.
     *
     * - Tag: Participant.
     */
    public func getName() -> String {
        return name
    }

    /**
     * Changes the name of the remote participant. The name of the remote participant can be shown above his video in
     * the conference media stream and recording. The name changing is an asynchronous operation, that's why this
     * method returns a `Promise` that either resolves with no value (if the operation succeeds) or rejects with an
     * `Error` (if the operation fails). The operation can succeed only if the [local participant](x-source-tag://Me)
     * plays a role of a [moderator](x-source-tag://ParticipantRole.MODERATOR).
     *
     * - Parameter name: The new name for the remote participant.
     *
     * - Returns: The promise that either resolves with no value or rejects with an `Error`.
     *
     * - Tag: Participant.setName
     */
    @discardableResult public func setName(_ name: String) -> Promise<Void> {
        let requestDTO = [ "name":  name ]
        return context.newHttpPatch("/participants/" + self.id, requestDTO).then({ responseDTO in
            self.name = name
        })
    }

    /**
     * Returns the current [role](x-source-tag://ParticipantRole) of the remote participant. The role defines a set of
     * permissions which the remote participant is granted.
     *
     * - Returns: The current role of the remote participant.
     *
     * - Tag: Participant.getRole
     */
    public func getRole() -> ParticipantRole {
        return role
    }

    /**
     * Changes the [role](x-source-tag://ParticipantRole) of the remote participant. The role defines a set of
     * permissions which the remote participant is granted. The role changing is an asynchronous operation, that's why
     * this method returns a `Promise` that either resolves with no value (if the operation succeeds) or rejects with
     * an `Error (if the operation fails). The operation can succeed only if the [local participant](x-source-tag://Me)
     * plays a role of a [moderator](x-source-tag://ParticipantRole.MODERATOR).
     *
     * - Parameter role: The new role for the remote participant.
     *
     * - Returns: The promise that either resolves with no value or rejects with an `Error`.
     *
     * - Tag: Participant.setRole
     */
    @discardableResult public func setRole(_ role: ParticipantRole) -> Promise<Void> {
        let requestDTO = [ "role":  role.rawValue ]
        return context.newHttpPatch("/participants/" + self.id, requestDTO).then({ responseDTO in
            self.role = role
        })
    }

    /**
     * Returns the current [layout](x-source-tag://ConferenceLayout) of the remote participant. The layout determines
     * arrangement of videos in [conference media stream](x-source-tag://Conference.getMediaStream) which the
     * participant receives.
     *
     * - Returns: The current layout of the remote participant.
     *
     * - Tag: Participant.getLayout
     */
    public func getLayout() -> ConferenceLayout {
        return layout
    }

    /**
     * Changes the [layout](x-source-tag://ConferenceLayout) of the remote participant. The layout determines
     * arrangement of videos in [conference media stream](x-source-tag://Conference.getMediaStream) which the
     * participant receives. The layout changing is an asynchronous operation, that's why this method returns a
     * `Promise` that either resolves with no value (if the operation succeeds) or rejects with an `Error` (if the
     * operation fails). The operation can succeed only if the [local participant](x-source-tag://Me) plays a role of
     * a [moderator](x-source-tag://ParticipantRole.MODERATOR).
     *
     * - Parameter layout: The new layout for the remote participant.
     *
     * - Returns: The promise that either resolves with no value or rejects with an `Error`.
     *
     * - Tag: Participant.setLayout
     */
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
     * Checks whether the remote participant is streaming primary audio (i.e. audio taken from his microphone). If both
     * this method and [isStreamingVideo](x-source-tag://Participant.isStreamingVideo) return `false` then the
     * participant is not streaming the primary media stream at all.
     *
     * - Returns: The boolean value which indicates if the remote participant is streaming primary audio or not.
     *
     * - Tag: Participant.isStreamingAudio
     */
    public func isStreamingAudio() -> Bool {
        return media.isAudio()
    }

    /**
     * Checks whether the remote participant is streaming primary video (i.e. video taken from his camera). If both
     * this method and [isStreamingAudio](x-source-tag://Participant.isStreamingAudio) return `false` then the
     * participant is not streaming the primary media stream at all.
     *
     * - Returns: The boolean value which indicates if the remote participant is streaming primary video or not.
     *
     * - Tag: Participant.isStreamingVideo
     */
    public func isStreamingVideo() -> Bool {
        return media.isVideo()
    }

    /**
     * Returns the [primary media stream](x-source-tag://MediaStream) of the remote participant. The primary media
     * stream is intended for streaming video and audio taken from a camera and a microphone of participant's iOS
     * device, respectively. You can get and play the primary media stream at any moment regardless of whether the
     * participant is streaming its primary video/audio or not: if the participant started or stopped streaming its
     * primary video or/and audio, the returned media stream would be updated automatically.
     *
     * - Returns: The primary media stream of the remote participant.
     *
     * - Tag: Participant.getMediaStream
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
     * Checks whether the remote participant is streaming secondary audio (i.e. an arbitrary content with audio). If
     * both this method and [isStreamingSecondaryVideo](x-source-tag://Participant.isStreamingSecondaryVideo) return
     * `false` then the participant is not streaming secondary media stream at all.
     *
     * - Returns: The boolean value which indicates if the remote participant is streaming secondary audio or not.
     *
     * - Tag: Participant.isStreamingSecondaryAudio
     */
    public func isStreamingSecondaryAudio() -> Bool {
        return secondaryMedia.isAudio()
    }

    /**
     * Checks whether the remote participant is streaming secondary video (i.e. an arbitrary content with video). If
     * both this method and [isStreamingSecondaryAudio](x-source-tag://Participant.isStreamingSecondaryAudio) return
     * `false` then the participant is not streaming secondary media stream at all.
     *
     * - Returns: The boolean value which indicates if the remote participant is streaming secondary video or not.
     *
     * - Tag: Participant.isStreamingSecondaryVideo
     */
    public func isStreamingSecondaryVideo() -> Bool {
        return secondaryMedia.isVideo()
    }

    /**
     * Returns the [secondary media stream](x-source-tag://MediaStream) of the remote participant. The secondary media
     * stream is intended for streaming an arbitrary audio/video content, e.g. for sharing a screen of the
     * participant's iOS device. You can get and play the secondary media stream at any moment regardless of whether
     * the participant is streaming its secondary video/audio or not: if the participant started or stopped streaming
     * its secondary video or/and audio, the returned media stream would be updated automatically.
     *
     * - Returns: The secondary media stream of the remote participant.
     *
     * - Tag: Participant.getSecondaryMediaStream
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
