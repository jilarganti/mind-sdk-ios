public enum ParticipantRole: String {

    case ATTENDEE = "attendee"
    case SPEAKER = "speaker"
    case MODERATOR = "moderator"

    static func fromString(_ string: String) -> ParticipantRole {
        return ParticipantRole(rawValue: string)!
    }
    
}
