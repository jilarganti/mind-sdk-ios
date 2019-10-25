public class Message {

    class func fromDTO(_ dto: [String: Any]) -> Message {
        return Message(dto["id"] as! String,
                       dto["sentTo"] as! String,
                       dto["sentBy"] as! String,
                       dto["sentAt"] as! Int64,
                       dto["text"] as! String,
                       dto["persistent"] as! Bool)
        
    }

    private let id: String
    private let sentTo: String
    private let sentBy: String
    private let sentAt: Int64
    private let text: String
    private let persistent: Bool

    private init(_ id: String, _ sentTo: String, _ sentBy: String, _ sentAt: Int64, _ text: String, _ persistent: Bool) {
        self.id = id
        self.sentTo = sentTo
        self.sentBy = sentBy
        self.sentAt = sentAt
        self.text = text
        self.persistent = persistent
    }

    public func getId() -> String {
        return id
    }

    public func getSentTo() -> String {
        return sentTo
    }

    public func getSentBy() -> String {
        return sentBy
    }

    public func getSentAt() -> Int64 {
        return sentAt
    }

    public func getText() -> String {
        return text
    }

    public func isPersistent() -> Bool {
        return persistent
    }

}
