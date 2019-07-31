public enum ConferenceLayout: String {

    case MOSAIC = "mosaic"
    case SELECTOR = "selector"
    
    static func fromString(_ string: String) -> ConferenceLayout {
        return ConferenceLayout(rawValue: string)!
    }
    
}
