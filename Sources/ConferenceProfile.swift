@available(*, deprecated, message: "Recent versions of Mind API use automatic quality adaptation, so there is no need to set profile anymore")
public enum ConferenceProfile: String {

    case HIGH = "high"
    case MIDDLE = "middle"
    case LOW = "low"

    static func fromString(_ string: String) -> ConferenceProfile {
        return ConferenceProfile(rawValue: string)!
    }

}
