import Promises
import WebRTC

/**
 * ***
 * MindSDK class is the entry point of Mind iOS SDK. It contains static methods for
 * [joining](x-source-tag://MindSDK.join2) and [leaving](x-source-tag://MindSDK.exit2) conferences, for getting
 * [camera](x-source-tag://MindSDK.getCamera) and [microphone](x-source-tag://MindSDK.getMicrophone), and for
 * [creating local media streams](x-source-tag://MindSDK.createMediaStream). But before you can do all this, the SDK
 * should be initialized:
 *
 * ```
 * @UIApplicationMain
 * class AppDelegate: UIResponder, UIApplicationDelegate {
 *
 *     func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
 *         MindSDK.initialize()
 *         return true
 *     }
 *
 * }
 * ```
 *
 * Thread-Safety: all methods of MindSDK class can be called on the main thread only. Calling these methods on another
 * thread will result in an `Error` or undefined behavior.
 *
 * - Tag: MindSDK
 */
public class MindSDK {

    public static let VERSION: String = "4.19.0-SNAPSHOT"

    @available(*, deprecated, message: "This map should be removed in the Mind iOS SDK 5.0.0")
    private static var sessions = [Conference: Session]()

    private static var peerConnectionFactory: RTCPeerConnectionFactory!
    private static var microphone: Microphone!
    private static var camera: Camera!

    private init() {}

    /**
     * Initializes Mind iOS SDK. The initialization should be completed only once before calling any other method of
     * the MindSDK class.
     */
    public static func initialize() {
        if (peerConnectionFactory == nil) {
            RTCInitFieldTrialDictionary(["WebRTC-LegacySimulcastLayerLimit": "Disabled", "WebRTC-FlexFEC-03-Advertised": "Disabled", "WebRTC-FlexFEC-03": "Disabled" ])
            RTCInitializeSSL()
            peerConnectionFactory = RTCPeerConnectionFactory(encoderFactory: DefaultVideoEncoderFactory(), decoderFactory: DefaultVideoDecoderFactory())
            peerConnectionFactory.setOptions(RTCPeerConnectionFactoryOptions())
        }
        if (microphone == nil) {
            microphone = Microphone(peerConnectionFactory)
        }
        if (camera == nil) {
            camera = Camera(peerConnectionFactory)
        }
    }

    /**
     * Returns the [microphone](x-source-tag://Microphone) of the iOS device.
     *
     * - Returns: The microphone of the iOS device.
     *
     * - Tag: MindSDK.getMicrophone
     */
    public static func getMicrophone() -> Microphone {
        return microphone
    }

    /**
     * Returns the [camera](x-source-tag://Camera) of the iOS device.
     *
     * - Returns: The camera of the iOS device.
     *
     * - Tag: MindSDK.getCamera
     */
    public static func getCamera() -> Camera {
        return camera
    }

    /**
     * Creates [local media stream](x-source-tag://MediaStream) with audio and video from the specified suppliers. The
     * `nil` value can be passed instead of one of the suppliers to create audio-only or video-only media stream. Even
     * if audio/video supplier wasn't `nil` it doesn't mean that the result media stream would automatically contain
     * audio/video, e.g. [Microphone](x-source-tag://Microphone) (as a supplier of audio) and
     * [Camera](x-source-tag://Camera) (as a supplier of video) supply no audio and no video, respectively, till they
     * are acquired and after they were released.
     *
     * - Parameter audioSupplier: The audio supplier or `nil` to create video-only media stream.
     * - Parameter videoSupplier: The video supplier or `nil` to create audio-only media stream.
     *
     * - Returns: The created media stream.
     *
     * - Tag: MindSDK.createMediaStream
     */
    public static func createMediaStream(_ audioSupplier: MediaStreamAudioSupplier!, _ videoSupplier: MediaStreamVideoSupplier!) -> MediaStream {
        if (audioSupplier == nil && videoSupplier == nil) {
            preconditionFailure("Can't create MediaStream of `nil` audio supplier and `nil` video supplier")
        }
        return MediaStream("local", audioSupplier, videoSupplier)
    }

    /**
     * Establishes a participation session (aka joins the conference) on behalf of the participant with the specified
     * token. The third argument is a listener which will be notified about all the changes in the conference. The
     * establishment is an asynchronous operation, that's why this method returns a `Promise` that either resolves with
     # a [participation session](x-source-tag://Session) (if the operation succeeded) or rejects with an
     * `Error` (if the operation failed).
     *
     * - Parameter uri: The URI of the conference.
     * - Parameter token: The token of the participant on behalf of whom we are joining the conference.
     * - Parameter listener: The listener that should notifications about all the changes in the conference.
     *
     * - Returns: The promise that either resolves with a a participation session or rejects with an `Error`.
     *
     * - Tag: MindSDK.join2
     */
    public static func join2(_ uri: String, _ token: String, _ listener: SessionListener!) -> Promise<Session> {
        class DefaultSessionListener: SessionListener {}
        if (uri.range(of: "^https?://[^/]+/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/?$", options: .regularExpression) == nil) {
            preconditionFailure("Conference URI is malformed")
        }
        let session = Session(uri, token, SessionListenerWrapper(listener ?? DefaultSessionListener()))
        return session.open().then({ conference in
            sessions[conference] = session
            return session
        })
    }

    @available(*, deprecated, message: "Use MindSDK.join2 instead")
    public static func join(_ uri: String, _ token: String, _ listener: ConferenceListener!) -> Promise<Conference> {
        print("MindSDK: MindSDK.join is deprecated and will be removed in the Mind iOS SDK 5.0.0")
        if (uri.range(of: "^https?://[^/]+/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/?$", options: .regularExpression) == nil) {
            preconditionFailure("Conference URI is malformed")
        }
        class DefaultConferenceListener: ConferenceListener {}
        let session = Session(uri, token, listener ?? DefaultConferenceListener())
        return session.open().then({ conference in
            sessions[conference] = session
        })
    }

    /**
     * Terminates an [established participation session](x-source-tag://MindSDK.join2) (aka leaves the conference). The
     # termination is an idempotent synchronous operation. The session object itself and all other objects related to
     # the session are not functional after the leaving.
     *
     * - Parameter session: The participation session which should be terminated.
     *
     * - Tag: MindSDK.exit2
     */
    public static func exit2(_ session: Session) {
        sessions.removeValue(forKey: session.getConference())
        session.close()
    }

    @available(*, deprecated, message: "Use MindSDK.exit2 instead")
    public static func exit(_ conference: Conference) {
        print("MindSDK: MindSDK.exit is deprecated and will be removed in the Mind iOS SDK 5.0.0")
        if let session = sessions.removeValue(forKey: conference) {
            session.close()
        }
    }

    static func createPeerConnection() -> RTCPeerConnection {
        let configuration = RTCConfiguration()
        configuration.sdpSemantics = RTCSdpSemantics.unifiedPlan
        let constraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
        let pc = peerConnectionFactory.peerConnection(with: configuration, constraints: constraints, delegate: nil)!
        pc.delegate = pc
        return pc
    }

}

@available(*, deprecated)
class SessionListenerWrapper: ConferenceListener {

    private let listener: SessionListener

    init(_ listener: SessionListener) {
        self.listener = listener
    }

    func onConferenceNameChanged(_ conference: Conference) {
        listener.onConferenceNameChanged(conference)
    }

    func onConferenceRecordingStarted(_ conference: Conference) {
        listener.onConferenceRecordingStarted(conference)
    }

    func onConferenceRecordingStopped(_ conference: Conference) {
        listener.onConferenceRecordingStopped(conference)
    }

    func onConferenceEnded(_ conference: Conference) {
        listener.onConferenceEnded(conference)
    }

    func onParticipantJoined(_ participant: Participant) {
        listener.onParticipantJoined(participant)
    }

    func onParticipantExited(_ participant: Participant) {
        listener.onParticipantExited(participant)
    }

    func onParticipantNameChanged(_ participant: Participant) {
        listener.onParticipantNameChanged(participant)
    }

    func onParticipantPriorityChanged(_ participant: Participant) {
        listener.onParticipantPriorityChanged(participant)
    }

    func onParticipantRoleChanged(_ participant: Participant) {
        listener.onParticipantRoleChanged(participant)
    }

    func onParticipantMediaChanged(_ participant: Participant) {
        listener.onParticipantMediaChanged(participant)
    }

    func onParticipantSecondaryMediaChanged(_ participant: Participant) {
        listener.onParticipantSecondaryMediaChanged(participant)
    }

    func onMeExpelled(_ me: Me) {
        listener.onMeExpelled(me)
    }

    func onMeNameChanged(_ me: Me) {
        listener.onMeNameChanged(me)
    }

    func onMePriorityChanged(_ me: Me) {
        listener.onMePriorityChanged(me)
    }

    func onMeRoleChanged(_ me: Me) {
        listener.onMeRoleChanged(me)
    }

    func onMeReceivedMessageFromApplication(_ me: Me, _ message: String) {
        listener.onMeReceivedMessageFromApplication(me, message)
    }

    func onMeReceivedMessageFromParticipant(_ me: Me, _ message: String, _ participant: Participant) {
        listener.onMeReceivedMessageFromParticipant(me, message, participant)
    }

}

extension RTCPeerConnection: RTCPeerConnectionDelegate {

    private struct Keys {
        static var onSignalingStateChange: UInt8 = 0
        static var onConnectionStateChange: UInt8 = 0
        static var onIceConnectionStateChange: UInt8 = 0
        static var onIceGatheringStateChange: UInt8 = 0
        static var onIceCandidate: UInt8 = 0
        static var onIceCandidatesRemoved: UInt8 = 0
        static var onAddStream: UInt8 = 0
        static var onRemoveStream: UInt8 = 0
        static var onDataChannel: UInt8 = 0
        static var onRenegotiationNeeded: UInt8 = 0
        static var onTrack: UInt8 = 0
    }

    var onSignalingStateChange: ((RTCSignalingState) -> Void) {
        get {
            guard let value = objc_getAssociatedObject(self, &Keys.onSignalingStateChange) as? ((RTCSignalingState) -> Void) else {
                return { _ in }
            }
            return value
        }
        set(newValue) {
            objc_setAssociatedObject(self, &Keys.onSignalingStateChange, newValue, objc_AssociationPolicy.OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    var onConnectionStateChange: ((RTCPeerConnectionState) -> Void) {
        get {
            guard let value = objc_getAssociatedObject(self, &Keys.onConnectionStateChange) as? ((RTCPeerConnectionState) -> Void) else {
                return { _ in }
            }
            return value
        }
        set(newValue) {
            objc_setAssociatedObject(self, &Keys.onConnectionStateChange, newValue, objc_AssociationPolicy.OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    var onIceConnectionStateChange: ((RTCIceConnectionState) -> Void) {
        get {
            guard let value = objc_getAssociatedObject(self, &Keys.onIceConnectionStateChange) as? ((RTCIceConnectionState) -> Void) else {
                return { _ in }
            }
            return value
        }
        set(newValue) {
            objc_setAssociatedObject(self, &Keys.onIceConnectionStateChange, newValue, objc_AssociationPolicy.OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    var onIceGatheringStateChange: ((RTCIceGatheringState) -> Void) {
        get {
            guard let value = objc_getAssociatedObject(self, &Keys.onIceGatheringStateChange) as? ((RTCIceGatheringState) -> Void) else {
                return { _ in }
            }
            return value
        }
        set(newValue) {
            objc_setAssociatedObject(self, &Keys.onIceGatheringStateChange, newValue, objc_AssociationPolicy.OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    var onIceCandidate: ((RTCIceCandidate) -> Void) {
        get {
            guard let value = objc_getAssociatedObject(self, &Keys.onIceCandidate) as? ((RTCIceCandidate) -> Void) else {
                return { _ in }
            }
            return value
        }
        set(newValue) {
            objc_setAssociatedObject(self, &Keys.onIceCandidate, newValue, objc_AssociationPolicy.OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    var onIceCandidatesRemoved: (([RTCIceCandidate]) -> Void) {
        get {
            guard let value = objc_getAssociatedObject(self, &Keys.onIceCandidatesRemoved) as? (([RTCIceCandidate]) -> Void) else {
                return { _ in }
            }
            return value
        }
        set(newValue) {
            objc_setAssociatedObject(self, &Keys.onIceCandidatesRemoved, newValue, objc_AssociationPolicy.OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    var onAddStream: ((RTCMediaStream) -> Void) {
        get {
            guard let value = objc_getAssociatedObject(self, &Keys.onAddStream) as? ((RTCMediaStream) -> Void) else {
                return { _ in }
            }
            return value
        }
        set(newValue) {
            objc_setAssociatedObject(self, &Keys.onAddStream, newValue, objc_AssociationPolicy.OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    var onRemoveStream: ((RTCMediaStream) -> Void) {
        get {
            guard let value = objc_getAssociatedObject(self, &Keys.onRemoveStream) as? ((RTCMediaStream) -> Void) else {
                return { _ in }
            }
            return value
        }
        set(newValue) {
            objc_setAssociatedObject(self, &Keys.onRemoveStream, newValue, objc_AssociationPolicy.OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    var onDataChannel: ((RTCDataChannel) -> Void) {
        get {
            guard let value = objc_getAssociatedObject(self, &Keys.onDataChannel) as? ((RTCDataChannel) -> Void) else {
                return { _ in }
            }
            return value
        }
        set(newValue) {
            objc_setAssociatedObject(self, &Keys.onDataChannel, newValue, objc_AssociationPolicy.OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    var onRenegotiationNeeded: (() -> Void) {
        get {
            guard let value = objc_getAssociatedObject(self, &Keys.onRenegotiationNeeded) as? (() -> Void) else {
                return {}
            }
            return value
        }
        set(newValue) {
            objc_setAssociatedObject(self, &Keys.onRenegotiationNeeded, newValue, objc_AssociationPolicy.OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    var onTrack: ((RTCRtpReceiver, [RTCMediaStream]) -> Void) {
        get {
            guard let value = objc_getAssociatedObject(self, &Keys.onTrack) as? ((RTCRtpReceiver, [RTCMediaStream]) -> Void) else {
                return { _, _ in }
            }
            return value
        }
        set(newValue) {
            objc_setAssociatedObject(self, &Keys.onTrack, newValue, objc_AssociationPolicy.OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    public func peerConnection(_ peerConnection: RTCPeerConnection, didChange stateChanged: RTCSignalingState) {
        onSignalingStateChange(stateChanged)
    }

    public func peerConnection(_ peerConnection: RTCPeerConnection, didAdd stream: RTCMediaStream) {
        onAddStream(stream)
    }

    public func peerConnection(_ peerConnection: RTCPeerConnection, didRemove stream: RTCMediaStream) {
        onRemoveStream(stream)
    }

    public func peerConnectionShouldNegotiate(_ peerConnection: RTCPeerConnection) {
        onRenegotiationNeeded()
    }

    public func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceConnectionState) {
        onIceConnectionStateChange(newState)
    }

    public func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceGatheringState) {
        onIceGatheringStateChange(newState)
    }

    public func peerConnection(_ peerConnection: RTCPeerConnection, didGenerate candidate: RTCIceCandidate) {
        onIceCandidate(candidate)
    }

    public func peerConnection(_ peerConnection: RTCPeerConnection, didRemove candidates: [RTCIceCandidate]) {
        onIceCandidatesRemoved(candidates)
    }

    public func peerConnection(_ peerConnection: RTCPeerConnection, didOpen dataChannel: RTCDataChannel) {
        onDataChannel(dataChannel)
    }

    public func peerConnection(_ peerConnection: RTCPeerConnection, didAdd rtpReceiver: RTCRtpReceiver, streams mediaStreams: [RTCMediaStream]) {
        onTrack(rtpReceiver, mediaStreams)
    }

    public func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCPeerConnectionState) {
        onConnectionStateChange(newState)
    }

    public func createDataChannel(_ label: String, _ configuration: RTCDataChannelConfiguration) -> RTCDataChannel {
        let dataChannel = dataChannel(forLabel: label, configuration: configuration)!
        dataChannel.delegate = dataChannel
        return dataChannel
    }

}

extension RTCDataChannel: RTCDataChannelDelegate {

    private struct Keys {
        static var onStateChange: UInt8 = 0
        static var onMessage: UInt8 = 0
        static var onBufferedAmountChange: UInt8 = 0
    }

    var onStateChange: ((RTCDataChannelState) -> Void) {
        get {
            guard let value = objc_getAssociatedObject(self, &Keys.onStateChange) as? ((RTCDataChannelState) -> Void) else {
                return { _ in }
            }
            return value
        }
        set(newValue) {
            objc_setAssociatedObject(self, &Keys.onStateChange, newValue, objc_AssociationPolicy.OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    var onMessage: ((RTCDataBuffer) -> Void) {
        get {
            guard let value = objc_getAssociatedObject(self, &Keys.onMessage) as? ((RTCDataBuffer) -> Void) else {
                return { _ in }
            }
            return value
        }
        set(newValue) {
            objc_setAssociatedObject(self, &Keys.onMessage, newValue, objc_AssociationPolicy.OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    var onBufferedAmountChange: ((UInt64) -> Void) {
        get {
            guard let value = objc_getAssociatedObject(self, &Keys.onBufferedAmountChange) as? ((UInt64) -> Void) else {
                return { _ in }
            }
            return value
        }
        set(newValue) {
            objc_setAssociatedObject(self, &Keys.onBufferedAmountChange, newValue, objc_AssociationPolicy.OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    public func dataChannelDidChangeState(_ dataChannel: RTCDataChannel) {
        onStateChange(dataChannel.readyState)
    }

    public func dataChannel(_ dataChannel: RTCDataChannel, didReceiveMessageWith buffer: RTCDataBuffer) {
        onMessage(buffer)
    }

    public func dataChannel(_ dataChannel: RTCDataChannel, didChangeBufferedAmount amount: UInt64) {
        onBufferedAmountChange(amount)
    }

}

class DefaultVideoEncoderFactory: RTCDefaultVideoEncoderFactory {

    override func supportedCodecs() -> [RTCVideoCodecInfo] {
        return [ RTCVideoCodecInfo(name: kRTCVideoCodecVp8Name) ]
    }

}

class DefaultVideoDecoderFactory: RTCDefaultVideoDecoderFactory {

    override func supportedCodecs() -> [RTCVideoCodecInfo] {
        return [ RTCVideoCodecInfo(name: kRTCVideoCodecVp8Name) ]
    }

}
