import Foundation
import Promises

public class Me: Participant {

    override class func fromDTO(_ context: ConferenceContext, _ dto: [String: Any]) -> Me {
        return Me(context, dto["id"] as! String,
                  dto["name"] as! String,
                  ParticipantRole.fromString(dto["role"] as! String),
                  ConferenceLayout.fromString(dto["layout"] as! String),
                  ParticipantMedia.fromDTO(dto["media"] as! [ String: Any]),
                  ParticipantMedia.fromDTO(dto["secondaryMedia"] as! [ String: Any]))

    }

    // Thread-Safety: immutable references to thread-safe objects
    private let publication: WebRtcPublication
    private let secondaryPublication: WebRtcPublication

    private override init(_ context: ConferenceContext, _ id: String, _ name: String, _ role: ParticipantRole, _ layout: ConferenceLayout, _ media: ParticipantMedia, _ secondaryMedia: ParticipantMedia) {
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

    /**
     * Sends a text message to the application.
     *
     * - Parameter message: The text of the message.
     * - Returns: The {@link CompletableFuture} that resolves when sending is completed.
     */
    @discardableResult public func sendMessageToApplication(_ message: String) -> Promise<Void> {
        let result = Promise<Void>.pending()
        context.execute {
            self.context.newHttpPost("/messages", [ "sendTo":  self.context.getApplicationId(), "text":  message, "persistent":  false ], { data, response, error in
                do {
                    if let error = error {
                        throw error
                    }
                    self.context.executeOnMainThread {
                        result.fulfill(())
                    }
                } catch {
                    result.reject(error)
                }
            })
        }
        return result
    }

    /**
     * Sends a text message to a participant.
     *
     * - Parameter message: The text of the message.
     * - Parameter participant The participant which the message should be sent to.
     * - Returns: The {@link CompletableFuture} that resolves when sending is completed.
     */
    @discardableResult public func sendMessageTo(_ message: String, _ participant: Participant) -> Promise<Void> {
        let result = Promise<Void>.pending()
        context.execute {
            self.context.newHttpPost("/messages", [ "sendTo":  participant.getId(), "text":  message, "persistent":  false ], { data, response, error in
                do {
                    if let error = error {
                        throw error
                    }
                    self.context.executeOnMainThread {
                        result.fulfill(())
                    }
                } catch {
                    result.reject(error)
                }
            })
        }
        return result
    }

    /**
     * Sends a text message to all in the conference, i.e. to the application and to all participants at once.
     *
     * - Parameter message: The text of the message.
     * - Returns: The {@link CompletableFuture} that resolves when sending is completed.
     */
    @discardableResult public func sendMessageToAll(_ message: String) -> Promise<Void> {
        let result = Promise<Void>.pending()
        context.execute {
            self.context.newHttpPost("/messages", [ "sendTo":  self.context.getConferenceId(), "text":  message, "persistent":  false ], { data, response, error in
                do {
                    if let error = error {
                        throw error
                    }
                    self.context.executeOnMainThread {
                        result.fulfill(())
                    }
                } catch {
                    result.reject(error)
                }
            })
        }
        return result
    }

    override func destroy() {
        publication.close(false)
        secondaryPublication.close(false)
        super.destroy()
    }

}
