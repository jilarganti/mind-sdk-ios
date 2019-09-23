import Foundation
import Promises

public class Conference {

    // Thread-Safety: immutable references to thread-safe objects
    private let uri: String
    private let id: String
    private let listener: ConferenceListener
    private let context: ConferenceContext // We "prepare" and "release" context on the main thread only
    private let subscription: WebRtcSubscription

    // Thread-Safety: accessed only on the context thread
    private var ws: ConferenceWebSocket!
    private var recoveryDelay: Int = 0
    private var recoveryWorkItem: DispatchWorkItem!

    // Thread-Safety: accessed only on the main thread
    private var name: String!
    private var profile: ConferenceProfile!
    private var me: Me!
    private var participants: [Participant]
    private var messages: [Message]
    private var index: [String: Any]
    private var recordingURL: String!
    private var recordingStarted: Bool = false
    private var layout: ConferenceLayout!

    /**
     * Creates and returns Conference object that represents the conference with a given URL. The second
     * argument used for registering a conference listener which will notify local participant about all the
     * actions of the remote participants. The created object isn't operational till local participant {@link
     * Conference#join joined} conference.
     *
     * - Parameter uri: The URI of the conference
     * - Parameter listener: The conference listener to get notifications about the actions of remote participants
     */
    public init(uri: String, listener: ConferenceListener) {
        self.uri = uri.replacingOccurrences(of: "/+$", with: "", options: .regularExpression)
        self.id = self.uri.replacingOccurrences(of: "^.+/", with: "", options: .regularExpression)
        self.listener = listener
        self.profile = nil
        self.name = nil
        self.participants = [Participant]()
        self.messages = [Message]()
        self.index = [String: Any]()
        context = ConferenceContext(self.uri)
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
                                guard let json = try JSONSerialization.jsonObject(with: data, options: []) as? [String: AnyObject] else { return }
                                if self.me == nil {
                                    self.me = Me.fromJSON(self.context, (json["participants"] as! [Any])[0] as! [String: Any])
                                    self.index["/participants/" + self.me.getId()] = self.me
                                    self.updateEntireModel(json, false)
                                } else {
                                    self.updateEntireModel(json, true)
                                }
                                self.context.execute {
                                    self.recoveryDelay = 0
                                    if (!joined) {
                                        joined = true
                                        result.fulfill(self.me)
                                    }
                                }
                            } catch {
                                recover(error)
                            }
                        }
                    })
                }
            }
            self.ws.onMessageReceived = { message in
                self.context.execute {
                    do {
                        let json = try JSONSerialization.jsonObject(with: message.data(using: .utf8)!, options: []) as! [String: Any]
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
                        recover(error)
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
                            self.context.executeOnMainThread {
                                self.listener.onConferenceEnded()
                                self.exit()
                            }
                        case 4001:
                            self.context.executeOnMainThread {
                                self.listener.onParticipantExpelled(self.me)
                                self.exit()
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
            if self.ws != nil{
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

    @available(*, deprecated, message: "This method is deprecated and will be removed soon")
    public func getProfile() -> ConferenceProfile {
        return profile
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
            subscription.close()
            subscription.open(mode, [:])
        }
        return subscription.getMediaStream()
    }

    @available(*, deprecated, message: "Use getMediaStream method without layout argument instead and set layout through setLayout method of Participant class")
    public func getMediaStream(_ mode: StreamingMode, _ layout: ConferenceLayout) -> MediaStream {
        if (subscription.getMode() != mode || layout != self.layout) {
            self.layout = layout
            subscription.close()
            subscription.open(mode, [ "layout": layout.rawValue ])
        }
        return subscription.getMediaStream()
    }

    private func updateEntireModel(_ json: [String: Any], _ fire: Bool) {
        updateModelItem("/", json, fire)
        let participants = json["participants"] as! [[String: Any]]
        var participantIds = Set<String>()
        // Remove missing and offline participants
        for i in 0..<participants.count {
            let participant = participants[i]
            if (participant["online"] as! Bool) {
                participantIds.insert(participant["id"] as! String)
            }
        }
        for i in (0..<self.participants.count).reversed() {
            if(!participantIds.contains(self.participants[i].getId())) {
                deleteModelItem("/participants/" + self.participants[i].getId(), fire)
            }
        }
        // Update existent participants and add new participants
        for i in 0..<participants.count {
            let participant = participants[i]
            if (participant["online"] as! Bool) {
                if (index["/participants/" + (participant["id"] as! String)] != nil) {
                    updateModelItem("/participants/" + (participant["id"] as! String), participant, fire)
                } else {
                    createModelItem("/participants/" + (participant["id"] as! String), participant, fire)
                }
            }
        }
        // Add new messages
        let messages = json["messages"] as! [[String: Any]]
        for i in 0..<messages.count {
            let message = messages[i]
            createModelItem("/messages/" + (message["id"] as! String), message, fire)
        }
    }

    private func createModelItem(_ location: String, _ json: [String: Any], _ fire: Bool) {
        if (location.starts(with: "/participants/")) {
            if (json["online"] as! Bool) {
                let participant = Participant.fromJSON(context, json)
                participants.append(participant)
                index[location] = participant
                if (fire) {
                    context.executeOnMainThread {
                        self.listener.onParticipantJoined(participant)
                    }
                }
            }
        } else if (location.starts(with: "/messages/")) {
            let message = Message.fromJSON(json)
            if (message.isPersistent()) {
                messages.append(message)
                index[location] = message // FIXME: Do we really need to index messages, since they are never deleted?
            }
            if (fire) {
                context.executeOnMainThread {
                    self.listener.onConferenceMessageReceived(message)
                }
            }
        }
    }

    private func updateModelItem(_ location: String, _ json: [String: Any], _ fire: Bool) {
        if (location == "/") {
            profile = ConferenceProfile.fromString(json["profile"] as! String)
            if (name != (json["name"] as! String)) {
                name = json["name"] as? String
                if (fire) {
                    context.executeOnMainThread {
                        self.listener.onConferenceNameChanged(self.name)
                    }
                }
            }
            let recording = json["recording"] as! [String: Any]
            if (recordingStarted != recording["started"] as! Bool) {
                recordingStarted = recording["started"] as! Bool
                if (fire) {
                    if (recordingStarted) {
                        context.executeOnMainThread {
                            self.listener.onConferenceRecordingStarted()
                        }
                    } else {
                        context.executeOnMainThread {
                            self.listener.onConferenceRecordingStopped()
                        }
                    }
                }
            }
        } else if (location.starts(with: "/participants/")) {
            if (json["online"] as! Bool) {
                if (index[location] != nil) {
                    let participant = index[location] as! Participant
                    if (participant.updateName(json["name"] as! String)) {
                        if (fire) {
                            context.executeOnMainThread {
                                self.listener.onParticipantNameChanged(participant, participant.getName())
                            }
                        }
                    }
                    if (participant.updateRole(ParticipantRole.fromString(json["role"] as! String))) {
                        if (fire) {
                            context.executeOnMainThread {
                                self.listener.onParticipantRoleChanged(participant, participant.getRole())
                            }
                        }
                    }
                    if (participant.updateLayout(ConferenceLayout.fromString(json["layout"] as! String))) {
                        if (fire) {
                            context.executeOnMainThread {
                                self.listener.onParticipantLayoutChanged(participant, participant.getLayout())
                            }
                        }
                    }
                    if (participant.updateMedia(ParticipantMedia.fromJSON(json["media"] as! [String: Any]))) {
                        if (fire) {
                            context.executeOnMainThread {
                                self.listener.onParticipantMediaChanged(participant, participant.getMedia().isVideo(), participant.getMedia().isAudio())
                            }
                        }
                    }
                    if (participant.updateSecondaryMedia(ParticipantMedia.fromJSON(json["secondaryMedia"] as! [String: Any]))) {
                        if (fire) {
                            context.executeOnMainThread {
                                self.listener.onParticipantSecondaryMediaChanged(participant, participant.getSecondaryMedia().isVideo(), participant.getSecondaryMedia().isAudio())
                            }
                        }
                    }
                } else {
                    createModelItem(location, json, fire)
                }
            } else {
                deleteModelItem(location, fire)
            }
        }
    }

    private func deleteModelItem(_ location: String, _ fire: Bool) {
        if (location.starts(with: "/participants/")) {
            let participant = index[location] as! Participant
            if let participantIndex = self.participants.firstIndex(where: {$0 === participant}) {
                self.participants.remove(at: participantIndex)
                index.removeValue(forKey: location)
                if (fire) {
                    context.executeOnMainThread {
                        self.listener.onParticipantExited(participant)
                    }
                }
            }
        }

    }

}
