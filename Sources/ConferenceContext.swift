import Foundation
import Starscream
import Promises

class ConferenceContext {

    // Thread-Safety: immutable references to thread-safe objects
    private let currentContext = DispatchSpecificKey<ConferenceContext>()
    private let conferenceURI: String
    private let listener: ConferenceListener
    private let dispatchQueue: DispatchQueue

    // Thread-Safety: accessed only on the context thread
    private var token: String!

    // Thread-Safety: accessed with a lock on `self`
    private var destroyed: Bool!

    init(_ conferenceURI: String, _ listener: ConferenceListener) {
        self.conferenceURI = conferenceURI
        self.listener = listener
        self.dispatchQueue = DispatchQueue(label: conferenceURI, qos: .userInitiated)
    }

    func getApplicationId() -> String {
        return conferenceURI.components(separatedBy: "/")[3]
    }

    func getConferenceId() -> String {
        return conferenceURI.components(separatedBy: "/")[4]
    }

    func prepare(_ token: String) {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        self.destroyed = false
        dispatchQueue.async {
            self.token = token
            self.dispatchQueue.setSpecific(key: self.currentContext, value: self)
        }
    }

    func destroy() {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        destroyed = true
    }

    @discardableResult func execute(_ function: @escaping () -> Void) -> DispatchWorkItem {
        let item = DispatchWorkItem(block: {
            function()
        })
        objc_sync_enter(self)
        let destroyed = self.destroyed!
        objc_sync_exit(self)
        if (!destroyed) {
            if (DispatchQueue.getSpecific(key: currentContext) === self) {
                item.perform()
            } else {
                dispatchQueue.async(execute: item)
            }
        }
        return item
    }

    @discardableResult func schedule(_ function: @escaping () -> Void, _ delayMs: Int) -> DispatchWorkItem {
        let item = DispatchWorkItem(block: {
            function()
        })
        objc_sync_enter(self)
        let destroyed = self.destroyed!
        objc_sync_exit(self)
        if (!destroyed) {
            dispatchQueue.asyncAfter(deadline: .now() + .milliseconds(delayMs), execute: item)
        }
        return item
    }

    func executeOnMainThread(_ function: @escaping () -> Void) {
        let item = DispatchWorkItem(block: {
            function()
        })
        DispatchQueue.main.async(execute: item)
    }

    func scheduleOnMainThread(_ function: @escaping () -> Void, _ delayMs: Int) {
        let item = DispatchWorkItem(block: {
            function()
        })
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(delayMs), execute: item)
    }

    @discardableResult func newHttpGet(_ relativeURI: String, _ cancellation: ((URLSessionDataTask) -> Void)? = nil) -> Promise<[String: Any]> {
        let result = Promise<[String: Any]>.pending()
        var request = URLRequest(url: URL(string: conferenceURI + relativeURI)!)
        request.httpMethod = "GET"
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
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
                        result.reject(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Can't POST to \(self.conferenceURI + relativeURI) :  \(response.statusCode)"]))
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
        var request = URLRequest(url: URL(string: conferenceURI + relativeURI)!)
        request.httpMethod = "POST"
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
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
                        result.reject(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Can't POST to \(self.conferenceURI + relativeURI) :  \(response.statusCode)"]))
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
        var request = URLRequest(url: URL(string: conferenceURI + relativeURI)!)
        request.httpMethod = "PATCH"
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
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
                        result.reject(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Can't PATCH to \(self.conferenceURI + relativeURI) :  \(response.statusCode)"]))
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
        precondition(DispatchQueue.getSpecific(key: currentContext) === self, "Not on context thread")
        var request = URLRequest(url: URL(string: conferenceURI)!)
        request.timeoutInterval = 10
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        return WebSocket(request: request)
    }

    func fireOnConferenceNameChanged(_ conference: Conference) {
        executeOnMainThread({ self.listener.onConferenceNameChanged(conference.getName()) })
    }

    func fireOnConferenceRecordingStarted(_ conference: Conference) {
        executeOnMainThread({ self.listener.onConferenceRecordingStarted() })
    }

    func fireOnConferenceRecordingStopped(_ conference: Conference) {
        executeOnMainThread({ self.listener.onConferenceRecordingStopped() })
    }

    func fireOnConferenceEnded(_ conference: Conference) {
        executeOnMainThread({ self.listener.onConferenceEnded() })
    }

    func fireOnParticipantJoined(_ participant: Participant) {
        executeOnMainThread({ self.listener.onParticipantJoined(participant) })
    }

    func fireOnParticipantExited(_ participant: Participant) {
        executeOnMainThread({ self.listener.onParticipantExited(participant) })
    }

    func fireOnParticipantExpelled(_ participant: Participant) {
        executeOnMainThread({ self.listener.onParticipantExpelled(participant) })
    }

    func fireOnParticipantNameChanged(_ participant: Participant) {
        executeOnMainThread({ self.listener.onParticipantNameChanged(participant, participant.getName()) })
    }

    func fireOnParticipantRoleChanged(_ participant: Participant) {
        executeOnMainThread({ self.listener.onParticipantRoleChanged(participant, participant.getRole()) })
    }

    func fireOnParticipantLayoutChanged(_ participant: Participant) {
        executeOnMainThread({ self.listener.onParticipantLayoutChanged(participant, participant.getLayout()) })
    }

    func fireOnParticipantMediaChanged(_ participant: Participant) {
        executeOnMainThread({ self.listener.onParticipantMediaChanged(participant, participant.isStreamingVideo(), participant.isStreamingAudio()) })
    }

    func fireOnParticipantSecondaryMediaChanged(_ participant: Participant) {
        executeOnMainThread({ self.listener.onParticipantSecondaryMediaChanged(participant, participant.isStreamingSecondaryVideo(), participant.isStreamingSecondaryAudio()) })
    }

    func fireOnMessageReceived(_ message: Message) {
        executeOnMainThread({ self.listener.onConferenceMessageReceived(message) })
    }

}
