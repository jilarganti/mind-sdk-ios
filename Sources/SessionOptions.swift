/**
 * ***
 * SessionOptions class represents a set of configuration options for a {@link Session participation session}. The
 * default constructor creates an instance of SessionOptions class with the default values for all configuration
 * options. If necessary, you can change any default value before passing the instance to the static
 * [join](x-source-tag://MindSDK.join) method of [MindSDK](x-source-tag://MindSDK) class:
 *
 * ```
 * let conferenceURI = "https://api.mind.com/<APPLICATION_ID>/<CONFERENCE_ID>"
 * let participantToken = "<PARTICIPANT_TOKEN>"
 * let options = SessionOptions()
 * options.setUseVp9ForSendingVideo(true)
 * MindSDK.join(conferenceURI, participantToken, options).then({ session in
 *     ...
 * })
 * ```
 *
 * Thread-Safety: all methods of MindSDK class can be called on the main thread only.
 *
 * - Tag: SessionOptions
 */
public class SessionOptions {

    // TODO: Replace `Bool!` with `Bool` in Mind iOS SDK 6.0.0
    private var useVp9ForSendingVideo: Bool!

    public init() {
        self.useVp9ForSendingVideo = false
    }

    init(_ options: SessionOptions) {
        self.useVp9ForSendingVideo = options.isUseVp9ForSendingVideo()
    }

    /**
     * Sets whether VP9 codec should be used for sending video or not. If `true` then any outgoing video will be
     * encoded with VP9 in SVC mode, otherwise — with VP8 in simulcast mode. The default value is `false`.
     *
     * - Parameter useVp9ForSendingVideo: Whether VP9 codec should be used for sending video or not.
     *
     * TODO: Replace `Bool!` with `Bool` in Mind iOS SDK 6.0.0
     *
     * - Tag: SessionOptions.setUseVp9ForSendingVideo
     */
    public func setUseVp9ForSendingVideo(_ useVp9ForSendingVideo: Bool!) {
        self.useVp9ForSendingVideo = useVp9ForSendingVideo
    }

    func isUseVp9ForSendingVideo() -> Bool! {
        return useVp9ForSendingVideo
    }

}
