import Foundation
import Promises

public class Conference {

    // Thread-Safety: immutable references to thread-safe objects
    private let uri: String
    private let id: String
    private let context: ConferenceContext // We "prepare" and "release" context on the main thread only
    private let subscription: WebRtcSubscription

    // Thread-Safety: accessed only on the context thread
    private var ws: ConferenceWebSocket!
    private var recoveryDelay: Int = 0
    private var recoveryWorkItem: DispatchWorkItem!
    private var notifications: [String]

    // Thread-Safety: accessed only on the main thread
    private var name: String!
    private var me: Me!
    private var participants: [Participant]
    private var messages: [Message]
    private var index: [String: Any]
    private var recordingURL: String!
    private var recordingStarted: Bool = false

    /**
     * Creates and returns Conference object that represents the conference with a given URI. The second
     * argument used for registering a conference listener which will notify local participant about all the
     * actions of the remote participants. The created object isn't operational till local participant {@link
     * Conference#join joined} conference.
     *
     * - Parameter uri: The URI of the conference
     * - Parameter listener: The conference listener to get notifications about the actions of remote participants
     */
    public init(uri: String, listener: ConferenceListener?) throws {
        if (uri.range(of: "^https?://[^/]+/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/?$", options: .regularExpression) == nil) {
            throw NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Conference URI is malformed"])
        }
        self.uri = uri.replacingOccurrences(of: "/+$", with: "", options: .regularExpression)
        self.id = uri.components(separatedBy: "/")[4];
        self.name = nil
        self.participants = [Participant]()
        self.messages = [Message]()
        self.index = [String: Any]()
        self.notifications = [String]()
        context = ConferenceContext(self.uri, listener ?? ConferenceListener())
        subscription = WebRtcSubscription("/media", context)
    }

    /**
     * Joins the conference on behalf of a participant with a given token. The joining is asynchronous operation which
     * assumes establishing a WebSocket connection with the server and loading the current conference state. The method
     * returns a {@link CompletableFuture} that either resolves to a {@link Me} (if joining succeed) or throws an
     * exception (if joining failed). Any failure of the WebSocket connection that happened after the {@link
     * CompletableFuture} had been resolved, would be recovered automatically, so that the {@link Me} will stay online
     * till we {@link Conference#exit() exit} the conference.
     *
     * - Parameter token: The token of the participant on behalf of whom we are joining the conference.
     * - Returns: The {@link CompletableFuture} that resolves to {@link Me}.
     */
    @discardableResult public func join(token: String) -> Promise<Me> {
        let result = Promise<Me>.pending()
        recordingURL = self.uri + "/recording?access_token=" + token
        context.prepare(token)
        context.execute {
            self.ws = ConferenceWebSocket(self.context)
            var joined = false
            let recover: ((Error) -> Void) = { error in
                self.context.execute {
                    if (joined) {
                        print("Participant session will be reopened in \(self.recoveryDelay) seconds after a failure \(error)")
                        self.notifications.removeAll()
                        self.recoveryWorkItem = self.context.schedule({ self.ws.open() }, self.recoveryDelay * 1000)
                        self.recoveryDelay = min(self.recoveryDelay + 1, 10)
                    } else {
                        result.reject(error)
                    }
                }
            }
            self.ws.onOpened = {
                self.context.execute {
                    print("Participant session opened")
                    self.context.newHttpGet("/?detailed=true", { data, response, error in
                        self.context.executeOnMainThread {
                            do {
                                if let error = error {
                                    throw error
                                }
                                guard let data = data else { return }
                                guard let dto = try JSONSerialization.jsonObject(with: data, options: []) as? [String: AnyObject] else { return }
                                if self.me == nil {
                                    self.me = Me.fromDTO(self.context, (dto["participants"] as! [Any])[0] as! [String: Any])
                                    self.index["/participants/" + self.me.getId()] = self.me
                                    self.updateEntireModel(dto, false)
                                } else {
                                    self.updateEntireModel(dto, true)
                                }
                                self.context.execute {
                                    self.recoveryDelay = 0
                                    if (!joined) {
                                        joined = true
                                        result.fulfill(self.me)
                                        self.processNotifications()
                                    }
                                }
                            } catch {
                                recover(error)
                            }
                        }
                    })
                }
            }
            self.ws.onMessageReceived = { notification in
                self.context.execute {
                    self.notifications.append(notification);
                    if (joined) {
                        self.processNotifications()
                    }
                }
            }
            self.ws.onStagnated = {
                self.context.execute {
                    print("Participant session stagnated")
                }
            }
            self.ws.onRecovered = {
                self.context.execute {
                    print("Participant session recovered")
                }
            }
            self.ws.onClosed = { code in
                self.context.execute {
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
            }
            self.ws.open()
        }
        return result
    }

    /**
     * Leaves the conference if it has been {@link Conference#join(String) joined}. The leaving is a asynchronous
     * operation which assumes closing all connections with the server and freeing all allocated resources. The method
     * returns a {@link CompletableFuture} that either resolves (if leaving succeed) or throws an exception (if leaving
     * failed). After leaving all the objects related to the conference shouldn't be used again.
     */
    @discardableResult public func exit() -> Promise<Void> {
        let result = Promise<Void>.pending()
        context.execute {
            if (self.recoveryWorkItem != nil) {
                self.recoveryWorkItem.cancel()
                self.recoveryWorkItem = nil
            }
            if (self.me != nil) {
                self.me.destroy()
                self.me = nil
            }
            for participant in self.participants {
                participant.destroy()
            }
            self.subscription.close()
            if (self.ws != nil) {
                self.ws.close()
                self.ws = nil
            }
            self.context.destroy()
            result.fulfill(())
        }
        return result
    }

    /**
     * Returns the ID of the conference. The ID is unique and never changes.
     *
     * - Returns: The ID of the conference.
     */
    public func getId() -> String {
        return id
    }

    /**
     * Returns the current name of the conference.
     *
     * - Returns: The current name of the conference
     */
    public func getName() -> String {
        return name
    }

    /**
     * Changes the name of the conference. Only a {@link ParticipantRole#MODERATOR MODERATOR} can change the name of
     * the conference. This is an asynchronous operation, that's why this method returns a {@link CompletableFuture}
     * that resolves when the name changing is completed.
     *
     * - Parameter name: The new name for the conference
     * - Returns: The {@link CompletableFuture} that resolves when the renaming is completed
     */
    @discardableResult public func setName(_ name: String) -> Promise<Void> {
        let result = Promise<Void>.pending()
        context.execute {
            self.context.newHttpPatch("/", [ "name":  name ], { data, response, error in
                do {
                    if let error = error {
                        throw error
                    }
                    self.context.executeOnMainThread {
                        self.name = name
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
     * Returns the local participant who the conference is tied to.
     *
     * - Returns: The local participant who the conference is tied to
     */
    public func getMe() -> Me {
        return me
    }

    /**
     * Returns the list of all remote participants.
     *
     * - Returns: The list of remote participants
     */
    public func getParticipants() -> [Participant]  {
        return participants
    }

    /**
     * Returns remote participant with the given ID or null, if remote participant with the given ID wasn't found.
     *
     * - Returns: The remote participant or null if it wasn't found
     */
    public func getParticipantById(_ participantId: String) -> Participant? {
        return index["/participants/" + participantId] as? Participant
    }

    /**
     * Checks whether the conference is at the moment being recorded or not.
     *
     * - Returns: The boolean value which indicates if the conference is at the moment being recorded or not.
     */
    public func isRecording() -> Bool {
        return recordingStarted
    }

    /**
     * Starts recording of the conference into a media file on the server. Only a participant who plays a role of
     * {@link ParticipantRole#MODERATOR MODERATOR} or an application who has created the conference can start the
     * recording. The method is asynchronous and returns a {@link CompletableFuture} that resolves when operation is
     * completed.
     *
     * - Returns: The {@link CompletableFuture} that resolves when the operation is completed.
     */
    @discardableResult public func startRecording() -> Promise<Void> {
        let result = Promise<Void>.pending()
        context.execute {
            self.context.newHttpPost("/recording/start", [:], { data, response, error in
                do {
                    if let error = error {
                        throw error
                    }
                    self.context.executeOnMainThread {
                        self.recordingStarted = true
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
     * Stops recording of the conference into a media file on the server. Only a participant who plays a role of
     * {@link ParticipantRole#MODERATOR MODERATOR} or an application who has created the conference can close the
     * recording. The method is asynchronous and returns a {@link CompletableFuture} that resolves when operation is
     * completed.
     *
     * - Returns: The {@link CompletableFuture} that resolves when the operation is completed.
     */
    @discardableResult public func stopRecording() -> Promise<Void> {
        let result = Promise<Void>.pending()
        context.execute {
            self.context.newHttpPost("/recording/start", [:], { data, response, error in
                do {
                    if let error = error {
                        throw error
                    }
                    self.context.executeOnMainThread {
                        self.recordingStarted = false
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
     * Returns personalized URL for downloading recording file. Any participant can get the URL, but only the one who
     * plays a role of {@link ParticipantRole#MODERATOR MODERATOR} or an application who has created the conference can
     * actually used it for downloading the recording file.
     *
     * - Returns: The personalized URL for downloading recording file.
     */
    public func getRecordingURL() -> String {
        return recordingURL
    }

    /**
     * This method returns {@link MediaStream} of the conference. The returned stream is a mix of all audios and videos
     * (excluding an audio of the local participant) that participants are at the moment streaming to the conference.
     * The videos in the {@link MediaStream} are arranged using {@link Participant#getLayout() current layout} of the
     * local participant. The returned stream could include one video track and one audio track. The track set depends
     * on the {@link StreamingMode} given as the first argument.
     *
     * - Parameter mode: The streaming mode which determines whether the returned {@link MediaStream} should
     *                   include audio and video tracks.
     *
     * - Returns: The {@link MediaStream} of the conference.
     */
    public func getMediaStream(_ mode: StreamingMode) -> MediaStream {
        if (subscription.getMode() != mode) {
            subscription.open(mode)
        }
        return subscription.getMediaStream()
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
                context.fireOnMessageReceived(message)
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
            context.executeOnMainThread {
                self.exit()
            }
        } else if (location == "/participants/me") { // FIXME: We have to use `me` alias here because we can be expelled from the conference before joining is completed (i.e. before the actual ID of `me` is known)
            context.fireOnParticipantExpelled(me)
            context.executeOnMainThread {
                self.exit()
            }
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
                print("Can't parse notification `\(notification)`: \(error)");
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
