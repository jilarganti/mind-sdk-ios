public enum ConferenceProfile: String {
    
    case HIGH = "high"
    case MIDDLE = "middle"
    case LOW = "low"
    
    static func fromString(_ string: String) -> ConferenceProfile {
        return ConferenceProfile(rawValue: string)!
    }
    
}
