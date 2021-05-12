import Foundation
import Starscream
import Promises

// Thread-Safety: any public method (except `executeOnMainThread`) can be called on the main thread only, `executeOnMainThread` can be called on any thread
class ConferenceSession {

    // Thread-Safety: `currentContext` can be accessed on any thread
    private let currentContext = DispatchSpecificKey<ConferenceSession>()

    private let uri: String
    private var token: String
    private let listener: ConferenceListener

    private var destroyed: Bool!

    private var ws: ConferenceWebSocket!
    private var recoveryDelay: Int = 0
    private var recoveryWorkItem: DispatchWorkItem!

    private var conference: Conference!

    private var notifications: [String]

    init(_ uri: String, _ token: String, _ listener: ConferenceListener) {
        self.uri = uri.replacingOccurrences(of: "/+$", with: "", options: .regularExpression)
        self.token = token
        self.listener = listener
        self.destroyed = true
        self.notifications = [String]()
    }

    func getApplicationId() -> String {
        return uri.components(separatedBy: "/")[3]
    }

    func getConferenceId() -> String {
        return uri.components(separatedBy: "/")[4]
    }

    func getRecordingURL() -> String {
        return uri + "/recording?access_token=" + token
    }

    func open() -> Promise<Conference> {
        destroyed = false
        let result = Promise<Conference>.pending()
        var joined = false
        let recover: ((Error) -> Void) = { error in
            if (joined) {
                print("Conference session will be reopened in \(self.recoveryDelay) seconds after a failure \(error)")
                self.notifications.removeAll()
                self.recoveryWorkItem = self.scheduleOnMainThread({ self.ws.open() }, self.recoveryDelay * 1000)
                self.recoveryDelay = min(self.recoveryDelay + 1, 10)
            } else {
                result.reject(error)
            }
        }
        ws = ConferenceWebSocket(self)
        ws.onOpened = {
            print("Conference session opened")
            self.newHttpGet("/?detailed=true").then({ responseDTO in
                if self.conference == nil {
                    self.conference = Conference.fromDTO(self, responseDTO)
                } else {
                    self.updateEntireModel(responseDTO)
                }
                self.recoveryDelay = 0
                if (!joined) {
                    joined = true
                    result.fulfill(self.conference)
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
            print("Conference session stagnated")
        }
        ws.onRecovered = {
            print("Conference session recovered")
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

    func close() {
        if (recoveryWorkItem != nil) {
            recoveryWorkItem.cancel()
            recoveryWorkItem = nil
        }
        if (conference != nil) {
            conference.destroy()
            conference = nil
        }
        if (ws != nil) {
            ws.close()
            ws = nil
        }
        destroyed = true
    }

    func executeOnMainThread(_ function: @escaping () -> Void) {
        if (Thread.isMainThread) {
            if (!self.destroyed) {
                function()
            }
        } else {
            let item = DispatchWorkItem(block: {
                if (!self.destroyed) {
                    function()
                }
            })
            DispatchQueue.main.async(execute: item)
        }
    }

    func scheduleOnMainThread(_ function: @escaping () -> Void, _ delayMs: Int) -> DispatchWorkItem {
        let item = DispatchWorkItem(block: {
            if (!self.destroyed) {
                function()
            }
        })
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(delayMs), execute: item)
        return item
    }

    func scheduleOnMainThreadWithFixedDelay(_ function: @escaping () -> Void, _ delayMs: Int) -> DispatchWorkItem {
        let result = DispatchWorkItem(block: {})
        var block: (() -> Void)! = nil
        block = {
            if (!self.destroyed && !result.isCancelled) {
                function()
                DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(delayMs), execute: DispatchWorkItem(block: block))
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(delayMs), execute: DispatchWorkItem(block: block))
        return result
    }

    @discardableResult func newHttpGet(_ relativeURI: String, _ cancellation: ((URLSessionDataTask) -> Void)? = nil) -> Promise<[String: Any]> {
        let result = Promise<[String: Any]>.pending()
        var request = createURLRequest(url: uri + relativeURI)
        request.httpMethod = "GET"
        request.setValue("application/json; charset=UTF-8", forHTTPHeaderField: "Content-Type")
        let task = URLSession.shared.dataTask(with: request) { (data, response, error) in
            do {
                if let error = error {
                    if ((error as NSError).code != NSURLErrorCancelled) {
                        result.reject(error)
                    }
                } else {
                    let response = response as! HTTPURLResponse
                    if (200...299 ~= response.statusCode) {
                        if let data = data, let dto = data.count > 0 ? try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] : [:] {
                            result.fulfill(dto)
                        } else {
                            result.reject(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Can't parse JSON : \(data as Optional)"]))
                        }
                    } else {
                        result.reject(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Can't POST to \(self.uri + relativeURI) :  \(response.statusCode)"]))
                    }
                }
            } catch {
                result.reject(error)
            }
        }
        cancellation?(task)
        task.resume()
        return result
    }

    @discardableResult func newHttpPost(_ relativeURI: String, _ dto: [ String: Any ], _ cancellation: ((URLSessionDataTask) -> Void)? = nil) -> Promise<[String: Any]> {
        let result = Promise<[String: Any]>.pending()
        var request = createURLRequest(url: uri + relativeURI)
        request.httpMethod = "POST"
        request.setValue("application/json; charset=UTF-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = try! JSONSerialization.data(withJSONObject: dto, options: [])
        let task = URLSession.shared.dataTask(with: request) { (data, response, error) in
            do {
                if let error = error {
                    if ((error as NSError).code != NSURLErrorCancelled) {
                        result.reject(error)
                    }
                } else {
                    let response = response as! HTTPURLResponse
                    if (200...299 ~= response.statusCode) {
                        if let data = data, let dto = data.count > 0 ? try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] : [:] {
                            result.fulfill(dto)
                        } else {
                            result.reject(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Can't parse JSON : \(data as Optional)"]))
                        }
                    } else {
                        result.reject(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Can't POST to \(self.uri + relativeURI) :  \(response.statusCode)"]))
                    }
                }
            } catch {
                result.reject(error)
            }
        }
        cancellation?(task)
        task.resume()
        return result
    }

    @discardableResult func newHttpPatch(_ relativeURI: String, _ dto: [ String: Any ], _ cancellation: ((URLSessionDataTask) -> Void)? = nil) -> Promise<[String: Any]> {
        let result = Promise<[String: Any]>.pending()
        var request = createURLRequest(url: uri + relativeURI)
        request.httpMethod = "PATCH"
        request.setValue("application/json; charset=UTF-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = try! JSONSerialization.data(withJSONObject: dto, options: [])
        let task = URLSession.shared.dataTask(with: request) { (data, response, error) in
            do {
                if let error = error {
                    if ((error as NSError).code != NSURLErrorCancelled) {
                        result.reject(error)
                    }
                } else {
                    let response = response as! HTTPURLResponse
                    if (200...299 ~= response.statusCode) {
                        if let data = data, let dto = data.count > 0 ? try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] : [:] {
                            result.fulfill(dto)
                        } else {
                            result.reject(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Can't parse JSON : \(data as Optional)"]))
                        }
                    } else {
                        result.reject(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Can't PATCH to \(self.uri + relativeURI) :  \(response.statusCode)"]))
                    }
                }
            } catch {
                result.reject(error)
            }
        }
        cancellation?(task)
        task.resume()
        return result
    }

    func newWebSocket() -> WebSocket {
        var request = createURLRequest(url: uri)
        request.timeoutInterval = 10
        return WebSocket(request: request)
    }

    func fireOnConferenceNameChanged(_ conference: Conference) {
        listener.onConferenceNameChanged(conference)
    }

    func fireOnConferenceRecordingStarted(_ conference: Conference) {
        listener.onConferenceRecordingStarted(conference)
    }

    func fireOnConferenceRecordingStopped(_ conference: Conference) {
        listener.onConferenceRecordingStopped(conference)
    }

    func fireOnConferenceEnded(_ conference: Conference) {
        listener.onConferenceEnded(conference)
    }

    func fireOnParticipantJoined(_ participant: Participant) {
        listener.onParticipantJoined(participant)
    }

    func fireOnParticipantExited(_ participant: Participant) {
        listener.onParticipantExited(participant)
    }

    func fireOnParticipantNameChanged(_ participant: Participant) {
        listener.onParticipantNameChanged(participant)
    }

    func fireOnParticipantPriorityChanged(_ participant: Participant) {
        listener.onParticipantPriorityChanged(participant)
    }

    func fireOnParticipantRoleChanged(_ participant: Participant) {
        listener.onParticipantRoleChanged(participant)
    }

    func fireOnParticipantLayoutChanged(_ participant: Participant) {
        listener.onParticipantLayoutChanged(participant)
    }

    func fireOnParticipantMediaChanged(_ participant: Participant) {
        listener.onParticipantMediaChanged(participant)
    }

    func fireOnParticipantSecondaryMediaChanged(_ participant: Participant) {
        listener.onParticipantSecondaryMediaChanged(participant)
    }

    func fireOnMeExpelled(_ me: Me) {
        listener.onMeExpelled(me)
    }

    func fireOnMeNameChanged(_ me: Me) {
        listener.onMeNameChanged(me)
    }

    func fireOnMePriorityChanged(_ me: Me) {
        listener.onMePriorityChanged(me)
    }

    func fireOnMeRoleChanged(_ me: Me) {
        listener.onMeRoleChanged(me)
    }

    func fireOnMeLayoutChanged(_ me: Me) {
        listener.onMeLayoutChanged(me)
    }

    func fireOnMeReceivedMessageFromApplication(_ me: Me, _ message: String) {
        listener.onMeReceivedMessageFromApplication(me, message)
    }

    func fireOnMeReceivedMessageFromParticipant(_ me: Me, _ message: String, _ participant: Participant) {
        listener.onMeReceivedMessageFromParticipant(me, message, participant)
    }

    private func updateEntireModel(_ dto: [String: Any]) {
        updateModelItem("/", dto)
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
        let participants = conference.getParticipants()
        for i in (0..<participants.count).reversed() {
            if(!onlineParticipantIDs.contains(participants[i].getId())) {
                deleteModelItem("/participants/" + participants[i].getId())
            }
        }
        // Update existent participants and add new participants
        for i in 0..<participantDTOs.count {
            let participantDTO = participantDTOs[i]
            if (participantDTO["online"] as! Bool) {
                let participant = conference.getParticipantById(participantDTO["id"] as! String)
                if (participant != nil) {
                    updateModelItem("/participants/" + (participantDTO["id"] as! String), participantDTO)
                } else {
                    createModelItem("/participants/" + (participantDTO["id"] as! String), participantDTO)
                }
            }
        }
    }

    private func createModelItem(_ location: String, _ dto: [String: Any]) {
        if (location.starts(with: "/participants/")) {
            if (dto["online"] as! Bool) {
                let participant = Participant.fromDTO(self, dto)
                conference.addParticipant(participant)
            }
        } else if (location.starts(with: "/messages/")) {
            let sentBy = dto["sentBy"] as! String
            if (sentBy == getApplicationId()) {
                fireOnMeReceivedMessageFromApplication(conference.getMe(), dto["text"] as! String)
            } else {
                fireOnMeReceivedMessageFromParticipant(conference.getMe(), dto["text"] as! String, conference.getParticipantById(sentBy)!)
            }
        }
    }

    private func updateModelItem(_ location: String, _ dto: [String: Any]) {
        if (location == "/") {
            conference.update(dto)
        } else if (location.starts(with: "/participants/")) {
            if (dto["online"] as! Bool) {
                if let participant = conference.getParticipantById(String(location["/participants/".endIndex..<location.endIndex])) {
                    participant.update(dto)
                } else {
                    createModelItem(location, dto)
                }
            } else {
                deleteModelItem(location)
            }
        }
    }

    private func deleteModelItem(_ location: String) {
        if (location == "/") {
            let conference = self.conference!
            MindSDK.exit(conference)
            fireOnConferenceEnded(conference)
        } else if (location == "/participants/me") { // FIXME: We have to use `me` alias here because we can be expelled from the conference before joining is completed (i.e. before the actual ID of `me` is known)
            let conference = self.conference!
            MindSDK.exit(conference)
            fireOnMeExpelled(conference.getMe())
        } else if (location.starts(with: "/participants/")) {
            if let participant = conference.getParticipantById(String(location["/participants/".endIndex..<location.endIndex])) {
                conference.removeParticipant(participant)
            }
        }
    }

    private func processNotifications() {
        for notification in notifications {
            do {
                let json = try JSONSerialization.jsonObject(with: notification.data(using: .utf8)!, options: []) as! [String: Any]
                switch (json["type"] as! String) {
                    case "created":
                        self.createModelItem(json["location"] as! String, json["resource"] as! [String: Any])
                    case "updated":
                        self.updateModelItem(json["location"] as! String, json["resource"] as! [String: Any])
                    case "deleted":
                        self.deleteModelItem(json["location"] as! String)
                    default:
                        break
                }
            } catch {
                print("Can't parse notification `\(notification)`: \(error)")
            }
        }
        notifications.removeAll()
    }

    private func createURLRequest(url: String) -> URLRequest {
        var request = URLRequest(url: URL(string: url)!)
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        request.setValue("Mind iOS SDK " + (Bundle(identifier: "org.cocoapods.MindSDK")?.infoDictionary?["CFBundleShortVersionString"] as! String), forHTTPHeaderField: "Mind-SDK")
        request.setValue("\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)", forHTTPHeaderField: "User-Agent")
        return request
    }

}
