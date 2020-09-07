import Foundation
import Starscream
import Promises

// Thread-Safety: any public method (except `executeOnMainThread`) can be called on the main thread only, `executeOnMainThread` can be called on any thread
class ConferenceContext {

    // Thread-Safety: immutable references to thread-safe objects
    private let currentContext = DispatchSpecificKey<ConferenceContext>()
    private let conferenceURI: String
    private let listener: ConferenceListener

    // Thread-Safety: accessed on the main thread only
    private var token: String!
    private var destroyed: Bool!

    init(_ conferenceURI: String, _ listener: ConferenceListener) {
        self.conferenceURI = conferenceURI
        self.listener = listener
        self.destroyed = true
    }

    func getApplicationId() -> String {
        return conferenceURI.components(separatedBy: "/")[3]
    }

    func getConferenceId() -> String {
        return conferenceURI.components(separatedBy: "/")[4]
    }

    func prepare(_ token: String) {
        self.token = token
        destroyed = false
    }

    func destroy() {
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
        var request = createURLRequest(url: conferenceURI + relativeURI)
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
        var request = createURLRequest(url: conferenceURI + relativeURI)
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
        var request = createURLRequest(url: conferenceURI + relativeURI)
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
        var request = createURLRequest(url: conferenceURI)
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

    func fireOnMeRoleChanged(_ me: Me) {
        listener.onMeRoleChanged(me)
    }

    func fireOnMeLayoutChanged(_ me: Me) {
        listener.onMeLayoutChanged(me)
    }

    func fireOnMeReceivedMessageFromApplication(_ me: Me, _ message: String) {
        listener.onMeReceivedMessageFromApplication(me, message);
    }

    func fireOnMeReceivedMessageFromParticipant(_ me: Me, _ message: String, _ participant: Participant) {
        listener.onMeReceivedMessageFromParticipant(me, message, participant);
    }

    private func createURLRequest(url: String) -> URLRequest {
        var request = URLRequest(url: URL(string: url)!)
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        request.setValue("Mind iOS SDK " + (Bundle(identifier: "org.cocoapods.MindSDK")?.infoDictionary?["CFBundleShortVersionString"] as! String), forHTTPHeaderField: "Mind-SDK")
        request.setValue("\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)", forHTTPHeaderField: "User-Agent")
        return request
    }

}
