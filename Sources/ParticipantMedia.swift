public class ParticipantMedia: Equatable {

    static func fromJSON(_ json: [String: Any]) -> ParticipantMedia {
        return ParticipantMedia(json["audio"] as! Bool, json["video"] as! Bool)
    }

    private let audio: Bool
    private let video: Bool
    
    init(_ audio: Bool, _ video: Bool) {
        self.audio = audio
        self.video = video
    }

    public func isAudio() -> Bool {
        return audio;
    }
    
    public func isVideo() -> Bool {
        return video;
    }

    public static func == (lhs: ParticipantMedia, rhs: ParticipantMedia) -> Bool {
        return lhs.audio == rhs.audio && lhs.video == rhs.video
    }

}
