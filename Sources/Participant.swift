import Foundation
import Promises

public class Participant {

    class func fromJSON(_ context: ConferenceContext, _ json: [String: Any]) -> Participant {
        return Participant(context, json["id"] as! String,
                           json["name"] as! String,
                           ParticipantRole.fromString(json["role"] as! String),
                           ConferenceLayout.fromString(json["layout"] as! String),
                           ParticipantMedia.fromJSON(json["media"] as! [ String: Any]),
                           ParticipantMedia.fromJSON(json["secondaryMedia"] as! [ String: Any]))
    }

    // Thread-Safety: immutable references to thread-safe objects
    private let context: ConferenceContext
    private let subscription: WebRtcSubscription
    private let secondarySubscription: WebRtcSubscription

    // Thread-Safety: accessed only on the main thread
    private let id: String
    private var name: String
    private var role: ParticipantRole
    private var layout: ConferenceLayout
    var media: ParticipantMedia
    var secondaryMedia: ParticipantMedia

    init(_ context: ConferenceContext, _ id: String, _ name: String, _ role: ParticipantRole, _ layout: ConferenceLayout, _ media: ParticipantMedia, _ secondaryMedia: ParticipantMedia) {
        self.context = context
        self.id = id
        self.name = name
        self.role = role
        self.layout = layout
        self.media = media
        self.subscription = WebRtcSubscription("/participants/" + id + "/media", context)
        self.secondaryMedia = secondaryMedia
        self.secondarySubscription = WebRtcSubscription("/participants/" + id + "/secondaryMedia", context)
    }

    public func getId() -> String {
        return id
    }

    public func getName() -> String {
        return name
    }

    @discardableResult public func setName(_ name: String) -> Promise<Void> {
        let result = Promise<Void>.pending()
        context.execute {
            self.context.newHttpPatch("/participants/" + self.id, [ "name":  name ], { data, response, error in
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

    func updateName(_ name: String) -> Bool {
        if (self.name != name) {
            self.name = name
            return true
        } else {
            return false
        }
    }

    public func getRole() -> ParticipantRole {
        return role
    }

    @discardableResult public func setRole(_ role: ParticipantRole) -> Promise<Void> {
        let result = Promise<Void>.pending()
        context.execute {
            self.context.newHttpPatch("/participants/" + self.id, [ "role":  role.rawValue ], { data, response, error in
                do {
                    if let error = error {
                        throw error
                    }
                    self.context.executeOnMainThread {
                        self.role = role
                        result.fulfill(())
                    }
                } catch {
                    result.reject(error)
                }
            })
        }
        return result
    }

    func updateRole(_ role: ParticipantRole) -> Bool {
        if (self.role != role) {
            self.role = role
            return true
        } else {
            return false
        }
    }

    public func getLayout() -> ConferenceLayout {
        return layout
    }

    @discardableResult public func setLayout(_ layout: ConferenceLayout) -> Promise<Void> {
        let result = Promise<Void>.pending()
        context.execute {
            self.context.newHttpPatch("/participants/" + self.id, [ "layout":  layout.rawValue ], { data, response, error in
                do {
                    if let error = error {
                        throw error
                    }
                    self.context.executeOnMainThread {
                        self.layout = layout
                        result.fulfill(())
                    }
                } catch {
                    result.reject(error)
                }
            })
        }
        return result
    }

    func updateLayout(_ layout: ConferenceLayout) -> Bool {
        if (self.layout != layout) {
            self.layout = layout
            return true
        } else {
            return false
        }
    }

    public func getMedia() -> ParticipantMedia {
        return media
    }

    func updateMedia(_ media: ParticipantMedia) -> Bool {
        if (self.media != media) {
            self.media = media
            return true
        } else {
            return false
        }
    }

    func getMediaStream(_ mode: StreamingMode) -> MediaStream {
        if (subscription.getMode() != mode) {
            subscription.close()
            subscription.open(mode, [:])
        }
        return subscription.getMediaStream()
    }

    public func getSecondaryMedia() -> ParticipantMedia {
        return secondaryMedia
    }

    func updateSecondaryMedia(_ secondaryMedia: ParticipantMedia) -> Bool {
        if (self.secondaryMedia != secondaryMedia) {
            self.secondaryMedia = secondaryMedia
            return true
        } else {
            return false
        }
    }

    func getSecondaryMediaStream(_ mode: StreamingMode) -> MediaStream {
        if (secondarySubscription.getMode() != mode) {
            secondarySubscription.close()
            secondarySubscription.open(mode, [:])
        }
        return secondarySubscription.getMediaStream()
    }

    func destroy() {
        subscription.close()
        secondarySubscription.close()
    }

}
