import Network
import Promises
import ReplayKit
import WebRTC

/**
 * ***
 * The `Screen` class represents the screen of an iOS device. It can be used for producing a video with the content of
 * the entire screen. The `Screen` class implements the
 * [MediaStreamVideoSupplier](x-source-tag://MediaStreamVideoSupplier) protocol, so it can be used as a source of
 * video for a local [MediaStream](x-source-tag://MediaStream). Each iOS device has a single screen, that's why there
 * is only one instance of the `Screen` class which can be got with the
 * [getScreen](x-source-tag://DeviceRegistry.getScreen) method of the [DeviceRegistry](x-source-tag://DeviceRegistry)
 * class.
 *
 * The `Screen` class can't access the device screen directly because iOS applications operate within a sandbox that
 * restricts access to content outside their own rendering context. That's why any application that wants to capture
 * the screen with the `Screen` class must also set up the [screen extension](x-source-tag://ScreenExtension) that will
 * capture raw video frames and push them across a shared
 * [App Group](https://developer.apple.com/documentation/Xcode/configuring-app-groups) to the only instance of the
 * `Screen` class. The identifier of that App Group must be specified with the `MindSDKAppGroup` key in the information
 * property list (in the `Info.plist` file) of any application target which uses the `Screen` class.
 *
 * ```
 * let deviceRegistry = MindSDK.getDeviceRegistry()
 * let screen = deviceRegistry.getScreen()
 * screen.setMaxResolution(1080, 2400)
 * screen.setMaxFps(5)
 * screen.setMaxBitrate(5000000)
 * let mySecondaryStream = MindSDK.createMediaStream(nil, screen)
 * me.setSecondaryMediaStream(mySecondaryStream)
 * screen.acquire().catch({ error in
 *     print("Screen can't be acquired: \(error)")
 * })
 * ```
 *
 * Thread-Safety: all methods of Screen class can be called on the main thread only. Calling these methods on another
 * thread will result in an `Error` or undefined behavior.
 *
 * - Tag: Screen
*/
public class Screen: MediaStreamVideoSupplier {

    private var consumers = Set<MediaStream>()

    private var activeToken: NSObjectProtocol!
    private let peerConnectionFactory: RTCPeerConnectionFactory
    private var videoSource: RTCVideoSource!
    private var screenCapturer: ScreenCapturer!
    private var videoTrack: RTCVideoTrack!
    private var acquiringPromise: Promise<Void>!

    private var maxWidth: Int = Int(UIScreen.main.nativeBounds.width)
    private var maxHeight: Int = Int(UIScreen.main.nativeBounds.height)
    private var maxFps: Int = 30
    private var maxBitrate: Int = 1_000_000
    private var screenExtensionBundleId: String!
    private var maxCapturingConfirmationTimeout: TimeInterval = 5
    private var adaptivity: Int = 1
    private var scale: Double = 1.0
    private var listener: ScreenListener!

    init(_ peerConnectionFactory: RTCPeerConnectionFactory) {
        self.peerConnectionFactory = peerConnectionFactory
    }

    /**
     * Sets the maximum resolution of the screen. The maximum resolution of the screen is width and height which the
     * screen video can't exceed. The maximum resolution can be changed at any moment regardless whether the screen is
     * acquired or not.
     *
     * - Parameter maxWidth: The maximum width of the screen.
     * - Parameter maxHeight: The maximum height of the screen.
     *
     * - Tag: Screen.setMaxResolution
     */
    public func setMaxResolution(_ maxWidth: Int, _ maxHeight: Int) {
        if (maxWidth <= 0) {
            preconditionFailure("Invalid maxWidth value: \(maxWidth)")
        }
        if (maxHeight <= 0) {
            preconditionFailure("Invalid height value: \(maxHeight)")
        }
        if (self.maxWidth != maxWidth || self.maxHeight != maxHeight) {
            self.maxWidth = maxWidth
            self.maxHeight = maxHeight
            if (videoTrack != nil) {
                screenCapturer.maxArea = maxWidth * maxHeight
            }
        }
    }

    /**
     * Sets the maximum frame rate of the screen. The maximum frame rate of the screen is a rate which the screen video
     * can't exceed. The maximum frame rate can be changed at any moment regardless whether the screen is acquired or
     * not.
     *
     * - Parameter maxFps: The maximum frame rate of the screen.
     *
     * - Tag: Screen.setMaxFps
     */
    public func setMaxFps(_ maxFps: Int) {
        if (maxFps <= 0) {
            preconditionFailure("Invalid maxFps value: \(maxFps)")
        }
        if (self.maxFps != maxFps) {
            self.maxFps = maxFps
            if (videoTrack != nil) {
                screenCapturer.maxFps = maxFps
            }
        }
    }

    /**
     * Sets the maximum bitrate of the screen. The maximum bitrate of the screen is a number of bits which each second
     * of video from the screen should not exceed while being transmitting over the network. The maximum bitrate can be
     * changed at any moment regardless whether the screen is acquired or not.
     *
     * - Parameter maxBitrate: The maximum bitrate of the screen.
     *
     * - Tag: Screen.setMaxBitrate
     */
    public func setMaxBitrate(_ maxBitrate: Int) {
        if (maxBitrate <= 100000) {
            preconditionFailure("Invalid maxBitrate value: \(maxBitrate)")
        }
        if (self.maxBitrate != maxBitrate) {
            self.maxBitrate = maxBitrate
            if (videoTrack != nil) {
                fireVideoBuffer()
            }
        }
    }

    /**
     * Sets the listener which should be notified of all events related to the screen. The listener can be changed at
     * any moment regardless whether the screen is acquired or not.
     *
     * - Parameter listener: The listener which should be notified of all events related to the screen.
     */
    public func setListener(_ listener: ScreenListener!) {
        self.listener = listener
    }

    /**
     * Sets the screen extension bundle ID. The screen extension bundle ID is the bundle ID of the
     * [screen extension](x-source-tag://ScreenExtension) that will be used for screen capturing. The screen extension
     * ID can be changed only if the screen is not acquired.
     *
     * - Parameter screenExtensionBundleId: The screen extension bundle ID.
     *
     * - Tag: Screen.setScreenExtensionBundleId
     */
    public func setScreenExtensionBundleId(_ screenExtensionBundleId: String!) {
        if (self.videoTrack != nil) {
            preconditionFailure("Can't change extensionId on the fly")
        }
        self.screenExtensionBundleId = screenExtensionBundleId
    }

    /**
     * Sets the maximum capturing confirmation timeout. The maximum capturing confirmation timeout is the maximum
     * number of seconds that [acquire](x-source-tag://Screen.acquire) method can wait before concluding that the user
     * dismissed screen capturing. The maximum capturing confirmation timeout can be changed only if the screen is not
     * acquired.
     *
     * - Parameter extensionMaxAwaitTimeout: The maximum capturing confirmation timeout.
     *
     * - Tag: Screen.setMaxCapturingConfirmationTimeout
     */
    public func setMaxCapturingConfirmationTimeout(_ maxCapturingConfirmationTimeout: TimeInterval!) {
        if (self.videoTrack != nil) {
            preconditionFailure("Can't change extensionMaxAwaitTimeout on the fly")
        }
        self.maxCapturingConfirmationTimeout = maxCapturingConfirmationTimeout
    }

    /**
     * Starts screen capturing. This is an asynchronous operation which assumes prompting the user to confirm screen
     * capturing and distributing the video with the content of the screen among all
     * [consumers](x-source-tag://MediaStream). This method returns a `Promise` which resolves with no value (if the
     * screen capturing starts successfully) or rejects with an `Error` (if the user dismissed screen capturing). If
     * the screen capturing has been already started, this method returns already resolved `Promise`.
     *
     * - Returns: The promise that either resolves with no value or rejects with an `Error`.
     *
     * - Tag: Screen.acquire
     */
    public func acquire() -> Promise<Void> {
        if (acquiringPromise == nil) {
            acquiringPromise = Promise<Void>.pending()
            let picker = RPSystemBroadcastPickerView(frame: .zero)
            picker.preferredExtension = screenExtensionBundleId
            picker.showsMicrophoneButton = false
            if let broadcastPickerButton = picker.subviews.first(where: { $0 is UIButton }) as? UIButton {
                videoSource = peerConnectionFactory.videoSource(forScreenCast: true)
                screenCapturer = ScreenCapturer(delegate: videoSource)
                screenCapturer.maxArea = maxWidth * maxHeight
                screenCapturer.maxFps = maxFps
                screenCapturer.onStoppedForcibly = { [weak self] in
                    guard let self = self else { return }
                    release()
                    if (self.listener != nil) {
                        self.listener.onScreenReleasedForcibly(self)
                    }
                }
                let startCapturePromise = screenCapturer.startCapture()
                startCapturePromise.then({
                    self.videoTrack = self.peerConnectionFactory.videoTrack(with: self.videoSource, trackId: UUID().uuidString)
                    self.fireVideoBuffer()
                    self.acquiringPromise.fulfill(())
                }).catch({ error in
                    self.screenCapturer.stopCapture()
                    self.screenCapturer = nil
                    self.videoSource = nil
                    self.acquiringPromise.reject(error)
                    self.acquiringPromise = nil
                })
                activeToken = NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
                    if (self.activeToken != nil) {
                        NotificationCenter.default.removeObserver(self.activeToken as Any)
                        self.activeToken = nil
                    }
                    startCapturePromise.timeout(self.maxCapturingConfirmationTimeout).catch({ error in
                        startCapturePromise.reject(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Screen capturing wasn't confirmed"]))
                    })
                }
                broadcastPickerButton.sendActions(for: .touchUpInside)
            } else {
                acquiringPromise.reject(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "ReplayKit internal view hierarchy changed"]))
            }
        }
        return acquiringPromise
    }

    /**
     * Stops screen capturing. This is a synchronous operation which assumes revoking previously distributed screen's
     * video. The stopping is idempotent: the method does nothing if the screen is not acquired, but it would fail if
     * it was called in the middle of acquisition.
     *
     * - Tag: Screen.release
     */
    public func release() {
        if (acquiringPromise != nil && videoTrack == nil) {
            preconditionFailure("Can't release screen in the middle of acquisition")
        }
        if (videoTrack != nil) {
            for consumer in consumers {
                consumer.onVideoBuffer(nil)
            }
            videoTrack = nil
            screenCapturer.stopCapture()
            screenCapturer = nil
            videoSource = nil
        }
        acquiringPromise = nil
    }

    public func addVideoConsumer(_ consumer: MediaStream) {
        consumers.insert(consumer)
        if (videoTrack != nil) {
            consumer.onVideoBuffer(MediaStreamVideoBuffer(videoTrack, false, Int.max, Int.max, maxBitrate, adaptivity, scale))
        } else {
            consumer.onVideoBuffer(nil)
        }
    }

    public func removeVideoConsumer(_ consumer: MediaStream) {
        if (consumers.remove(consumer) != nil) {
            consumer.onVideoBuffer(nil)
        }
    }

    private func fireVideoBuffer() {
        for consumer in consumers {
            consumer.onVideoBuffer(MediaStreamVideoBuffer(videoTrack, false, Int.max, Int.max, maxBitrate, adaptivity, scale))
        }
    }

}

private class ScreenCapturer: RTCVideoCapturer {

    struct FrameHeader {
        var width: Int
        var height: Int
        var pixelFormat: UInt32
        var yPlaneSize: Int
        var uvPlaneSize: Int
        var orientation: UInt32
        var pts: Int64
    }

    private static let ORIENTATION_TO_ROTATION: [UInt32: RTCVideoRotation] = [
        1: ._0,
        3: ._180,
        6: ._270,
        8: ._90
    ]

    private let socketPath: String
    private var listener: NWListener?
    private var connection: NWConnection?

    var maxArea: Int = Int.max
    var maxFps: Int = Int.max
    var onStoppedForcibly: (() -> Void)?

    override init(delegate: RTCVideoCapturerDelegate) {
        guard let appGroupId = Bundle.main.object(forInfoDictionaryKey: "MindSDKAppGroup") as? String else {
            preconditionFailure("Can't find 'MindSDKAppGroup' key in the information property list")
        }
        guard let appGroupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupId) else {
            preconditionFailure("App Group '\(appGroupId)' doesn't exist")
        }
        self.socketPath = appGroupURL.appendingPathComponent("screen.socket").path
        super.init(delegate: delegate)
    }

    func startCapture() -> Promise<Void> {
        let promise = Promise<Void>.pending()
        try? FileManager.default.removeItem(atPath: socketPath)
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = NWEndpoint.unix(path: socketPath)
        listener = try! NWListener(using: parameters)
        listener?.newConnectionHandler = { [weak self] connection in
            guard let self = self else { return }
            self.connection?.cancel()
            connection.start(queue: .main)
            self.connection = connection
            promise.fulfill(())
            self.receiveFrame()
        }
        listener?.start(queue: .main)
        return promise
    }

    func stopCapture() {
        connection?.cancel()
        connection = nil
        listener?.cancel()
        listener = nil
        try? FileManager.default.removeItem(atPath: socketPath)
    }

    private func receiveFrame() {
        connection?.send(content: [maxArea, maxFps].withUnsafeBytes { Data($0) }, completion: .contentProcessed({ [weak self] error in
            guard let self = self else { return }
            if (error != nil ) {
                self.onStoppedForcibly?()
                return
            }
            let frameSizeSize = MemoryLayout<Int>.size
            self.connection?.receive(minimumIncompleteLength: frameSizeSize, maximumLength: frameSizeSize) { [weak self] data, _, isComplete, error in
                guard let self = self else { return }
                if error != nil || isComplete {
                    self.onStoppedForcibly?()
                    return
                }
                if let data = data, !data.isEmpty, data.count == frameSizeSize {
                    let frameSize = data.withUnsafeBytes { ($0.load(as: Int.self)) }
                    self.connection?.receive(minimumIncompleteLength: Int(frameSize), maximumLength: Int(frameSize)) { [weak self] data, _, isComplete, error in
                        guard let self = self else { return }
                        if error != nil || isComplete {
                            self.onStoppedForcibly?()
                            return
                        }
                        self.receiveFrame()
                        if let data = data, !data.isEmpty, data.count == frameSize {
                            if let frame = self.deserializeFrame(data) {
                                self.delegate?.capturer(self, didCapture: frame)
                            }
                        }
                    }
                }
            }
        }))
    }

    private func deserializeFrame(_ data: Data) -> RTCVideoFrame?  {
        let frameHeader = data.withUnsafeBytes { $0.load(as: FrameHeader.self) }
        var pixelBuffer: CVPixelBuffer?
        // Leverage the backing IOSurface to achieve zero-copy rendering and efficient encoding.
        CVPixelBufferCreate(kCFAllocatorDefault, Int(frameHeader.width), Int(frameHeader.height), frameHeader.pixelFormat, [ kCVPixelBufferIOSurfacePropertiesKey as String: [:] ] as CFDictionary, &pixelBuffer)
        guard let pixelBuffer = pixelBuffer else { return nil }
        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }
        guard let yPlaneBaseAddress = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0) else { return nil }
        guard let uvPlaneBaseAddress = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 1) else { return nil }
        data.withUnsafeBytes { data in
            guard let dataBaseAddress = data.baseAddress else { return }
            memcpy(yPlaneBaseAddress, dataBaseAddress.advanced(by: MemoryLayout<FrameHeader>.size), Int(frameHeader.yPlaneSize))
            memcpy(uvPlaneBaseAddress, dataBaseAddress.advanced(by: MemoryLayout<FrameHeader>.size + Int(frameHeader.yPlaneSize)), Int(frameHeader.uvPlaneSize))
        }
        return RTCVideoFrame(buffer: RTCCVPixelBuffer(pixelBuffer: pixelBuffer), rotation: ScreenCapturer.ORIENTATION_TO_ROTATION[frameHeader.orientation]!, timeStampNs: frameHeader.pts)
    }

}
