import Promises
import WebRTC

/**
 * ***
 * MindSDK class is the entry point of Mind iOS SDK. It contains static methods for
 * [joining](x-source-tag://MindSDK.join) and [leaving](x-source-tag://MindSDK.exit) conferences, for getting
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

    private static var peerConnectionFactory: RTCPeerConnectionFactory!
    private static var microphone: Microphone!
    private static var camera: Camera!
    private static var mediaDeviceRegistry: MediaDeviceRegistry!

    private init() {}

    /**
     * Initializes Mind iOS SDK. The initialization should be completed only once before calling any other method of
     * the MindSDK class.
     */
    public static func initialize() {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        if (peerConnectionFactory == nil) {
            RTCInitFieldTrialDictionary([:])
            RTCInitializeSSL()
            peerConnectionFactory = RTCPeerConnectionFactory(encoderFactory: RTCDefaultVideoEncoderFactory(), decoderFactory: RTCDefaultVideoDecoderFactory())
            peerConnectionFactory.setOptions(RTCPeerConnectionFactoryOptions())
        }
        if (microphone == nil) {
            microphone = Microphone(peerConnectionFactory, false)
        }
        if (camera == nil) {
            camera = Camera(peerConnectionFactory)
        }
        if (mediaDeviceRegistry == nil) {
            mediaDeviceRegistry = MediaDeviceRegistry(frontCamera: Camera(peerConnectionFactory, .front),
                                                      backCamera: Camera(peerConnectionFactory, .back),
                                                      microphone: Microphone(peerConnectionFactory, true))

        }
    }

    @available(*, deprecated, message: "Use initialize() instead.")
    public static func prepare() {
        initialize()
    }

    /**
     * Returns the [microphone](x-source-tag://Microphone) of the iOS device.
     *
     * - Returns: The microphone of the iOS device.
     *
     * - Tag: MindSDK.getMicrophone
     */
    public static func getMicrophone() -> Microphone {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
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
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        return camera
    }

    @available(*, deprecated, message: "Use MindSDK.createMediaStream which takes suppliers instead")
    public static func createMediaStream(microphone: Microphone!, camera: Camera!) -> MediaStream {
        return createMediaStream(microphone, camera)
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
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        return MediaStream(audioSupplier, videoSupplier)
    }

    /**
     * Joins the conference on behalf of the participant with the specified token. The third argument is a listener
     * which will be notified about all the changes in the  conference. The joining is an asynchronous operation,
     * that's why this method returns a `Promise` that either resolves with a [Conference](x-source-tag://Conference)
     * (if the operation succeeded) or rejects with an `Error` (if the operation failed).
     *
     * - Parameter uri: The URI of the conference.
     * - Parameter token: The token of the participant on behalf of whom we are joining the conference.
     * - Parameter listener: The listener that should notifications about all the changes in the conference.
     *
     * - Returns: The promise that either resolves with a {@link Conference} or rejects with an `Error`.
     *
     * - Tag: MindSDK.join
     */
    public static func join(_ uri: String, _ token: String, _ listener: ConferenceListener) -> Promise<Conference> {
        let conference = Conference(uri: uri, listener: listener)
        return conference.join(token: token).then({ me in
            return conference
        })
    }

    /**
     * Leaves the conference if it has been [joined](x-source-tag://MindSDK.join). The leaving is an idempotent
     * synchronous operation. After the leaving the conference object itself and all other objects related to the
     * conference aren't functional.
     *
     * - Parameter conference: The conference which we are leaving.
     *
     * - Tag: MindSDK.exit
     */
    public static func exit(_ conference: Conference) {
        conference.exit()
    }

    @available(*, deprecated, message: "Use getCamera and getMicrophone directly instead")
    public static func getMediaDeviceRegistry() -> MediaDeviceRegistry {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        return mediaDeviceRegistry
    }

    @available(*, deprecated, message: "There is no need to call this method anymore.")
    public static func release() {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        if (MindSDK.peerConnectionFactory != nil) {
            mediaDeviceRegistry = nil
            camera = nil
            microphone = nil
            RTCCleanupSSL()
            peerConnectionFactory = nil
        }
    }

    static func createPeerConnection() -> RTCPeerConnection {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        let configuration = RTCConfiguration()
        configuration.sdpSemantics = RTCSdpSemantics.unifiedPlan
        let constraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
        let pc = peerConnectionFactory.peerConnection(with: configuration, constraints: constraints, delegate: nil)
        pc.delegate = pc
        return pc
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

}
