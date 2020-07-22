import Foundation
import Promises

/**
 * ***
 * Conference class is used for representing a conferences from point of view of the
 * [local participant](x-source-tag://Me). You can get a representation of the conference only after
 * [joining](x-source-tag://MindSDK.join) it on behalf of one of the participants. Conference class contains methods
 * for getting and setting parameters of the conference, for [starting](x-source-tag://Conference.startRecording) and
 * [stopping](x-source-tag://Conference.stopRecording) conference recording, for getting
 * [local](x-source-tag://Conference.getMe) and [remote](x-source-tag://Conference.getParticipants) participants, and
 * for getting [conference media stream](x-source-tag://Conference.getMediaStream):
 *
 * ```
 * let conferenceURI = "https://api.mind.com/<APPLICATION_ID>/<CONFERENCE_ID>"
 * let participantToken = "<PARTICIPANT_TOKEN>"
 * let conferenceListener = ConferenceListener()
 * MindSDK.join(conferenceURI, participantToken, conferenceListener).then({ me in
 *     let conferenceVideo = Video(frame: CGRect(x: 0, y: 0, width: 320, height: 180))
 *     let conferenceStream = conference.getMediaStream()
 *     conferenceVideo.setMediaStream(conferenceStream)
 *     addSubview(conferenceVideo)
 * })
 * ```
 *
 * Thread-Safety: all methods of Conference class can be called on the main thread only. Calling these methods on
 * another thread will result in an `Error` or undefined behavior.
 *
 *  - Tag: Conference
 */
public class Conference {

    // Thread-Safety: immutable references to thread-safe objects
    private let uri: String
    private let subscription: WebRtcSubscription
    private let mediaStream: MediaStream

    // Thread-Safety: all methods of `context` except `executeOnMainThread` are accessed on the main thread only
    private let context: ConferenceContext

    // Thread-Safety: accessed only on the main thread
    private var ws: ConferenceWebSocket!
    private var recoveryDelay: Int = 0
    private var recoveryWorkItem: DispatchWorkItem!
    private var notifications: [String]
    private var name: String!
    private var me: Me!
    private var participants: [Participant]
    private var messages: [Message]
    private var index: [String: Any]
    private var recordingURL: String!
    private var recordingStarted: Bool = false

    @available(*, deprecated, message: "Use MindSDK.join instead")
    public init(uri: String, listener: ConferenceListener?) {
        if (uri.range(of: "^https?://[^/]+/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/?$", options: .regularExpression) == nil) {
            preconditionFailure("Conference URI is malformed")
        }
        self.uri = uri.replacingOccurrences(of: "/+$", with: "", options: .regularExpression)
        self.name = nil
        self.participants = [Participant]()
        self.messages = [Message]()
        self.index = [String: Any]()
        self.notifications = [String]()
        self.context = ConferenceContext(self.uri, listener ?? ConferenceListener())
        self.subscription = WebRtcSubscription(context, "/media")
        self.mediaStream = MediaStream(subscription, subscription)
    }

    @available(*, deprecated, message: "Use MindSDK.join instead")
    @discardableResult public func join(token: String) -> Promise<Me> {
        let result = Promise<Me>.pending()
        recordingURL = self.uri + "/recording?access_token=" + token
        context.prepare(token)
        var joined = false
        let recover: ((Error) -> Void) = { error in
            if (joined) {
                print("Participant session will be reopened in \(self.recoveryDelay) seconds after a failure \(error)")
                self.notifications.removeAll()
                self.recoveryWorkItem = self.context.scheduleOnMainThread({ self.ws.open() }, self.recoveryDelay * 1000)
                self.recoveryDelay = min(self.recoveryDelay + 1, 10)
            } else {
                result.reject(error)
            }
        }
        ws = ConferenceWebSocket(context)
        ws.onOpened = {
            print("Participant session opened")
            self.context.newHttpGet("/?detailed=true").then({ responseDTO in
                if self.me == nil {
                    self.me = Me.fromDTO(self.context, (responseDTO["participants"] as! [Any])[0] as! [String: Any])
                    self.index["/participants/" + self.me.getId()] = self.me
                    self.updateEntireModel(responseDTO, false)
                } else {
                    self.updateEntireModel(responseDTO, true)
                }
                self.recoveryDelay = 0
                if (!joined) {
                    joined = true
                    result.fulfill(self.me)
                    self.processNotifications()
                }
            }).catch({ error in
                recover(error)
            })
        }
        ws.onMessageReceived = { notification in
            self.notifications.append(notification)
            if (joined) {
                self.processNotifications()
            }
        }
        ws.onStagnated = {
            print("Participant session stagnated")
        }
        ws.onRecovered = {
            print("Participant session recovered")
        }
        ws.onClosed = { code in
            switch (code) {
                case 4000:
                    self.notifications.append("{\"type\":\"deleted\",\"location\":\"/\"}")
                    if (joined) {
                        self.processNotifications()
                    }
                case 4001:
                    self.notifications.append("{\"type\":\"deleted\",\"location\":\"/participants/me\"}")  // FIXME: We have to use `me` alias here because we can be expelled from the conference before joining is completed (i.e. before the actual ID of `me` is known)
                    if (joined) {
                        self.processNotifications()
                    }
                default:
                    recover(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "WebSocket closed: \(code)"]))
            }
        }
        ws.open()
        return result
    }

    @available(*, deprecated, message: "Use MindSDK.exit instead")
    @discardableResult public func exit() -> Promise<Void> {
        let result = Promise<Void>.pending()
        if (recoveryWorkItem != nil) {
            recoveryWorkItem.cancel()
            recoveryWorkItem = nil
        }
        if (me != nil) {
            me.destroy()
            me = nil
        }
        for participant in participants {
            participant.destroy()
        }
        subscription.destroy()
        if (ws != nil) {
            ws.close()
            ws = nil
        }
        context.destroy()
        result.fulfill(())
        return result
    }

    /**
     * Returns the ID of the conference. The ID is unique and never changes.
     *
     * - Returns: The ID of the conference.
     *
     * - Tag: Conference.getId
     */
    public func getId() -> String {
        return context.getConferenceId()
    }

    /**
     * Returns the current name of the conference. The name of the conference can be shown above the video in the
     * conference media stream and recording.
     *
     * - Returns: The current name of the conference.
     *
     * - Tag: Conference.getName
     */
    public func getName() -> String {
        return name
    }

    /**
     * Changes the name of the conference. The name of the conference can be shown above the video in the conference
     * media stream and recording. The name changing is an asynchronous operation, that's why this method returns a
     * `Promise` that either resolves with no value (if the operation succeeds) or rejects with an `Error` (if the
     * operation fails). The operation can succeed only if the [local participant](x-source-tag://Me) plays a role of a
     * [moderator](x-source-tag://ParticipantRole.MODERATOR).
     *
     * - Parameter name: The new name for the conference.
     *
     * - Returns: The promise that either resolves with no value or rejects with an `Error`.
     *
     * - Tag: Conference.setName
     */
    @discardableResult public func setName(_ name: String) -> Promise<Void> {
        let requestDTO = [ "name":  name ]
        return context.newHttpPatch("/", requestDTO).then({ responseDTO in
            self.name = name
        })
    }

    /**
     * Returns the [local participant](x-source-tag://Me).
     *
     * - Returns: The local participant.
     *
     * - Tag: Conference.getMe
     */
    public func getMe() -> Me {
        return me
    }

    /**
     * Returns the list of all online [remote participants](x-source-tag://Participant).
     *
     * - Returns: The list of all remote participants.
     *
     * - Tag: Conference.getParticipants
     */
    public func getParticipants() -> [Participant]  {
        return participants
    }

    /**
     * Returns [remote participant](x-source-tag://Participant) with the specified ID or `nil` value, if it doesn't
     * exists or if it is offline.
     *
     * - Returns: The remote participant or `nil` value, if it doesn't exists or if it is offline.
     *
     * - Tag: Conference.getParticipantById
     */
    public func getParticipantById(_ participantId: String) -> Participant? {
        return index["/participants/" + participantId] as? Participant
    }

    /**
     * Checks whether the conference is being recorded or not.
     *
     * - Returns: The boolean value which indicates if the conference is being recorded or not.
     *
     * - Tag: Conference.isRecording
     */
    public func isRecording() -> Bool {
        return recordingStarted
    }

    /**
     * Starts recording of the conference. This is an asynchronous operation, that's why this method returns a `Promise`
     * that either resolves with no value (if the operation succeeds) or rejects with an `Error` (if the operation
     * fails). The operation can succeed only if the [local participant](x-source-tag://Me) plays a role of a
     * [moderator](x-source-tag://ParticipantRole.MODERATOR).
     *
     * - Returns: The promise that either resolves with no value or rejects with an `Error`.
     *
     * - Tag: Conference.startRecording
     */
    @discardableResult public func startRecording() -> Promise<Void> {
        let requestDTO: [String: Any] = [:]
        return context.newHttpPost("/recording/start", requestDTO).then({ responseDTO in
            self.recordingStarted = true
        })
    }

    /**
     * Stops recording of the conference. This is an asynchronous operation, that's why this method returns a `Promise`
     * that either resolves with no value (if the operation succeeds) or rejects with an `Error` (if the operation
     * fails). The operation can succeed only if the [local participant](x-source-tag://Me) plays a role of a
     * [moderator](x-source-tag://ParticipantRole.MODERATOR).
     *
     * - Returns: The promise that either resolves with no value or rejects with an `Error`.
     *
     * - Tag: Conference.stopRecording
     */
    @discardableResult public func stopRecording() -> Promise<Void> {
        let requestDTO: [String: Any] = [:]
        return context.newHttpPost("/recording/stop", requestDTO).then({ responseDTO in
            self.recordingStarted = false
        })
    }

    /**
     * Returns a URL for downloading the recording of the conference. The returned URL can be used for downloading only
     * if the [local participant](x-source-tag://Me) plays a role of a
     * [moderator](x-source-tag://ParticipantRole.MODERATOR).
     *
     * - Returns: The URL for downloading the recording of the conference.
     *
     * - Tag: Conference.getRecordingURL
     */
    public func getRecordingURL() -> String {
        return recordingURL
    }

    /**
     * Returns [media stream](x-source-tag://MediaStream) of the conference. The returned media stream stream is a mix
     * of all audios and videos (excluding only audio of the local participant) that participants are streaming at the
     * moment. The videos in the media stream are arranged using [current layout](x-source-tag://Me.getLayout) of the
     * [local participant](x-source-tag://Me). You can get and play the media stream of the conference at any time.
     *
     * - Returns: The media steam of the conference.
     *
     * - Tag: Conference.getMediaStream
     */
    public func getMediaStream() -> MediaStream {
        return mediaStream
    }

    @available(*, deprecated, message: "Use Conference.getMediaStream() instead.")
    public func getMediaStream(_ mode: StreamingMode) -> MediaStream {
        mediaStream.setMode(MediaStreamMode.of(mode.isAudio(), mode.isVideo()))
        return mediaStream
    }

    private func updateEntireModel(_ dto: [String: Any], _ fire: Bool) {
        updateModelItem("/", dto, fire)
        let participantDTOs = dto["participants"] as! [[String: Any]]
        // Build a set of IDs of online participants
        var onlineParticipantIDs = Set<String>()
        for i in 0..<participantDTOs.count {
            let participantDTO = participantDTOs[i]
            if (participantDTO["online"] as! Bool) {
                onlineParticipantIDs.insert(participantDTO["id"] as! String)
            }
        }
        // Remove missing and offline participants
        for i in (0..<self.participants.count).reversed() {
            if(!onlineParticipantIDs.contains(self.participants[i].getId())) {
                deleteModelItem("/participants/" + self.participants[i].getId(), fire)
            }
        }
        // Update existent participants and add new participants
        for i in 0..<participantDTOs.count {
            let participant = participantDTOs[i]
            if (participant["online"] as! Bool) {
                if (index["/participants/" + (participant["id"] as! String)] != nil) {
                    updateModelItem("/participants/" + (participant["id"] as! String), participant, fire)
                } else {
                    createModelItem("/participants/" + (participant["id"] as! String), participant, fire)
                }
            }
        }
        // Add new messages
        let messageDTOs = dto["messages"] as! [[String: Any]]
        for i in 0..<messageDTOs.count {
            let messageDTO = messageDTOs[i]
            createModelItem("/messages/" + (messageDTO["id"] as! String), messageDTO, fire)
        }
    }

    private func createModelItem(_ location: String, _ dto: [String: Any], _ fire: Bool) {
        if (location.starts(with: "/participants/")) {
            if (dto["online"] as! Bool) {
                let participant = Participant.fromDTO(context, dto)
                participants.append(participant)
                index[location] = participant
                if (fire) {
                    context.fireOnParticipantJoined(participant)
                }
            }
        } else if (location.starts(with: "/messages/")) {
            let message = Message.fromDTO(dto)
            if (message.isPersistent()) {
                messages.append(message)
                index[location] = message // FIXME: Do we really need to index messages, since they are never deleted?
            }
            if (fire) {
                if (message.getSentBy() == context.getApplicationId()) {
                    context.fireOnMeReceivedMessageFromApplication(me, message.getText())
                } else {
                    context.fireOnMeReceivedMessageFromParticipant(me, message.getText(), getParticipantById(message.getSentBy())!)
                }
            }
        }
    }

    private func updateModelItem(_ location: String, _ dto: [String: Any], _ fire: Bool) {
        if (location == "/") {
            update(dto, fire)
        } else if (location.starts(with: "/participants/")) {
            if (dto["online"] as! Bool) {
                if (index[location] != nil) {
                    let participant = index[location] as! Participant
                    participant.update(dto, fire)
                } else {
                    createModelItem(location, dto, fire)
                }
            } else {
                deleteModelItem(location, fire)
            }
        }
    }

    private func deleteModelItem(_ location: String, _ fire: Bool) {
        if (location == "/") {
            context.fireOnConferenceEnded(self)
            exit()
        } else if (location == "/participants/me") { // FIXME: We have to use `me` alias here because we can be expelled from the conference before joining is completed (i.e. before the actual ID of `me` is known)
            context.fireOnMeExpelled(me)
            exit()
        } else if (location.starts(with: "/participants/") && index[location] != nil) {
            let participant = index[location] as! Participant
            if let participantIndex = self.participants.firstIndex(where: {$0 === participant}) {
                self.participants.remove(at: participantIndex)
                index.removeValue(forKey: location)
                if (fire) {
                    context.fireOnParticipantExited(participant)
                }
            }
        }

    }

    private func processNotifications() {
        for notification in notifications {
            do {
                let json = try JSONSerialization.jsonObject(with: notification.data(using: .utf8)!, options: []) as! [String: Any]
                switch (json["type"] as! String) {
                    case "created":
                        self.createModelItem(json["location"] as! String, json["resource"] as! [String: Any], true)
                    case "updated":
                        self.updateModelItem(json["location"] as! String, json["resource"] as! [String: Any], true)
                    case "deleted":
                        self.deleteModelItem(json["location"] as! String, true)
                    default:
                        break
                }
            } catch {
                print("Can't parse notification `\(notification)`: \(error)")
            }
        }
        notifications.removeAll()
    }

    private func update(_ dto: [String: Any], _ fire: Bool) {
        if (name != (dto["name"] as! String)) {
            name = dto["name"] as? String
            if (fire) {
                context.fireOnConferenceNameChanged(self)
            }
        }
        let recording = dto["recording"] as! [String: Any]
        if (recordingStarted != recording["started"] as! Bool) {
            recordingStarted = recording["started"] as! Bool
            if (fire) {
                if (recordingStarted) {
                    context.fireOnConferenceRecordingStarted(self)
                } else {
                    context.fireOnConferenceRecordingStopped(self)
                }
            }
        }
    }

}
