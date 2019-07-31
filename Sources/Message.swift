public class Message {

    class func fromJSON(_ json: [String: Any]) -> Message {
        return Message(json["id"] as! String,
                       json["sentTo"] as! String,
                       json["sentBy"] as! String,
                       json["sentAt"] as! Int64,
                       json["text"] as! String,
                       json["persistent"] as! Bool)
        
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
