public enum ParticipantRole: String {

    /**
     * - Tag: ParticipantRole.ATTENDEE
     */
    case ATTENDEE = "attendee"

    /**
     * - Tag: ParticipantRole.SPEAKER
     */
    case SPEAKER = "speaker"

    /**
     * - Tag: ParticipantRole.MODERATOR
     */
    case MODERATOR = "moderator"

    static func fromString(_ string: String) -> ParticipantRole {
        return ParticipantRole(rawValue: string)!
    }

}
