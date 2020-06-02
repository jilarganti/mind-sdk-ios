import WebRTC

public class MindSDK {

    private static var peerConnectionFactory: RTCPeerConnectionFactory!
    private static var microphone: Microphone!
    private static var camera: Camera!
    private static var mediaDeviceRegistry: MediaDeviceRegistry!

    private init() {}

    public static func prepare() {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        if (MindSDK.peerConnectionFactory == nil) {
            RTCInitFieldTrialDictionary([:])
            RTCInitializeSSL()
            peerConnectionFactory = RTCPeerConnectionFactory(encoderFactory: RTCDefaultVideoEncoderFactory(), decoderFactory: RTCDefaultVideoDecoderFactory())
            peerConnectionFactory.setOptions(RTCPeerConnectionFactoryOptions())
            microphone = Microphone(peerConnectionFactory)
            camera = Camera(peerConnectionFactory)
            mediaDeviceRegistry = MediaDeviceRegistry(frontCamera: Camera(peerConnectionFactory, .front),
                                                      backCamera: Camera(peerConnectionFactory, .back),
                                                      microphone: microphone)

        }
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

    public static func createMediaStream(microphone: Microphone!, camera: Camera!) -> MediaStream {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        let stream = MediaStream()
        stream.onConsumptionStarted = {
            if (microphone != nil) {
                if (stream.getMode().isStreamingAudio()) {
                    microphone.acquire()
                    stream.setAudioTrack(peerConnectionFactory.audioTrack(with: microphone.getAudioSource(), trackId: UUID().uuidString))
                }
            }
            if (camera != nil) {
                if (stream.getMode().isStreamingVideo()) {
                    camera.acquire()
                    stream.setVideoTrack(peerConnectionFactory.videoTrack(with: camera.getVideoSource(), trackId: UUID().uuidString))
                }
            }
        }
        stream.onModeChanged = {
            if (microphone != nil) {
                if (stream.getMode().isStreamingAudio()) {
                    if (stream.getAudioTrack() == nil) {
                        microphone.acquire()
                        stream.setAudioTrack(peerConnectionFactory.audioTrack(with: microphone.getAudioSource(), trackId: UUID().uuidString))
                    }
                } else {
                    if (stream.getAudioTrack() != nil) {
                        stream.setAudioTrack(nil)
                        microphone.release()
                    }
                }
            }
            if (camera != nil) {
                if (stream.getMode().isStreamingVideo()) {
                    if (stream.getVideoTrack() == nil) {
                        camera.acquire()
                        stream.setVideoTrack(peerConnectionFactory.videoTrack(with: camera.getVideoSource(), trackId: UUID().uuidString))
                    }
                } else {
                    if (stream.getVideoTrack() != nil) {
                        stream.setVideoTrack(nil)
                        camera.release()
                    }
                }
            }
        }
        stream.onConsumptionStopped = {
            if (microphone != nil) {
                if (stream.getMode().isStreamingAudio()) {
                    stream.setAudioTrack(nil)
                    microphone.release()
                }
            }
            if (camera != nil) {
                if (stream.getMode().isStreamingVideo()) {
                    stream.setVideoTrack(nil)
                    camera.release()
                }
            }
        }
        stream.setMode(MediaStreamMode.of(microphone != nil, camera != nil))
        return stream
    }

    @available(*, deprecated, message: "Use getCamera and getMicrophone directly instead")
    public static func getMediaDeviceRegistry() -> MediaDeviceRegistry {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        return mediaDeviceRegistry
    }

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
