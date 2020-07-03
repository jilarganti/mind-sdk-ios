import Promises
import WebRTC

// Thread-Safety: any public method can be called on the main thread only
public class MindSDK {

    private static var peerConnectionFactory: RTCPeerConnectionFactory!
    private static var microphone: Microphone!
    private static var camera: Camera!
    private static var mediaDeviceRegistry: MediaDeviceRegistry!

    private init() {}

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

    public static func getMicrophone() -> Microphone {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        return microphone
    }

    public static func getCamera() -> Camera {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        return camera
    }

    @available(*, deprecated, message: "Use MindSDK.createMediaStream which takes suppliers instead")
    public static func createMediaStream(microphone: Microphone!, camera: Camera!) -> MediaStream {
        return createMediaStream(microphone, camera)
    }

    public static func createMediaStream(_ audioSupplier: MediaStreamAudioSupplier!, _ videoSupplier: MediaStreamVideoSupplier!) -> MediaStream {
        if (audioSupplier == nil && videoSupplier == nil) {
            preconditionFailure("Can't create MediaStream of `nil` audio supplier and `nil` video supplier")
        }
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        return MediaStream(audioSupplier, videoSupplier)
    }

    /**
     * Joins the conference on behalf of a participant with a given token. The third argument is a listener which will be notified about all the changes in the
     * conference. The joining is asynchronous operation which assumes establishing a connection with Mind API cloud and loading the current conference state.
     * The method returns a `Promise` that either resolves to a [Conference](x-source-tag://Conference) if joining succeed, or throws an exception if
     * joining failed. Any failure of the connection that happened after the `Promise`had been resolved, would be recovered automatically.
     *
     * - Parameter uri: The URI of the conference.
     * - Parameter token: The token of the participant on behalf of whom we are joining the conference.
     * - Parameter listener: The listener to get notifications about all the changes in the conference.
     *
     * - Returns: The {@link CompletableFuture} that resolves to {@link Conference}.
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
     * Leaves the conference if it has been [joined](x-source-tag://MindSDK.join). The leaving is a synchronous idempotent operation which assumes
     * closing all connections with the Mind API cloud and freeing all allocated resources. After the leaving the conference object itself and all other objects related
     * to the conference aren't functional.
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
