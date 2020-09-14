import WebRTC
import Promises

/**
 * ***
 * Camera class is used for representing all cameras of the iOS device. iOS doesn't allow capturing multiple cameras
 * simultaneously, that's why Mind iOS SDK represents all cameras with a single
 * [multi-facing](x-source-tag://Camera.setFacing) instance of Camera class that can be got with
 * [getCamera](x-source-tag://MindSDK.getCamera) method of [MindSDK](x-source-tag://MindSDK) class. Camera class
 * implements [MediaStreamVideoSupplier](x-source-tag://MediaStreamVideoSupplier) interface, so it can be used as a
 * source of video for local [MediaStream](x-source-tag://MediaStream).
 *
 * ```
 * let camera = MindSDK.getCamera()
 * camera.set(width: 1280, height: 720)
 * camera.set(fps: 25)
 * camera.set(facing: .front)
 * let myStream = MindSDK.createMediaStream(nil, camera)
 * me.setMediaStream(myStream)
 * camera.acquire().catch({ error in
 *     print("Camera can't be acquired: \(error)")
 * })
 * ```
 *
 * Thread-Safety: all methods of Camera class can be called on the main thread only. Calling these methods on another
 * thread will result in an `Error` or undefined behavior.
 *
 * - Tag: Camera
*/
public class Camera: MediaStreamVideoSupplier {

    private var consumers = Set<MediaStream>()

    private let peerConnectionFactory: RTCPeerConnectionFactory

    private var videoSource: RTCVideoSource!
    private var capturer: RTCCameraVideoCapturer!
    private var videoTrack: RTCVideoTrack!

    private var facing: AVCaptureDevice.Position = .front
    private var width: Int32 = 640
    private var height: Int32 = 480
    private var fps: Int = 30
    private let autoAcquiring: Bool

    init(_ peerConnectionFactory: RTCPeerConnectionFactory) {
        self.peerConnectionFactory = peerConnectionFactory
        self.autoAcquiring = false
    }

    init(_ peerConnectionFactory: RTCPeerConnectionFactory, _ facing: AVCaptureDevice.Position) {
        self.peerConnectionFactory = peerConnectionFactory
        self.facing = facing
        self.autoAcquiring = true
    }

    /**
     * Sets the facing (i.e. the actual camera device) which the camera should use for capturing video. The facing can
     * be set at any moment regardless whether the camera is acquired or not.
     *
     * - Parameter facing: The facing which the camera should use for capturing video.
     *
     * - Tag: Camera.setFacing
     */
    public func set(facing: AVCaptureDevice.Position) {
        if (facing == .unspecified) {
            preconditionFailure("Invalid facing value: \(facing)")
        }
        if (self.facing != facing) {
            self.facing = facing
            if (capturer != nil) {
                let device = findCamera(position: facing)
                capturer.startCapture(with: device, format: findFormat(device: device), fps: fps)
            }
        }
    }

    /**
     * Sets resolution which the camera should use for capturing video. The resolution can be set at any moment
     * regardless whether the camera is acquired or not.
     *
     * - Parameter width: The width which the camera should use for capturing video.
     * - Parameter height: The height which the camera should use for capturing video.
     *
     * - Tag: Camera.setResolution
     */
    public func set(width: Int32, height: Int32) {
        if (width <= 0) {
            preconditionFailure("Invalid width value: \(width)")
        }
        if (height <= 0) {
            preconditionFailure("Invalid height value: \(height)")
        }
        if (self.width != width || self.height != height) {
            self.width = width
            self.height = height
            if (capturer != nil) {
                let device = findCamera(position: facing)
                capturer.startCapture(with: device, format: findFormat(device: device), fps: fps)
            }
        }
    }

    /**
     * Sets frame rate which the camera should use for capturing video. The frame rate can be set at any moment
     * regardless whether the camera is acquired or not.
     *
     * - Parameter fps: The frame rate which the camera should use for capturing video.
     *
     * - Tag: Camera.setFps
     */
    public func set(fps: Int) {
        if (fps <= 0) {
            preconditionFailure("Invalid fps value: \(fps)")
        }
        if (self.fps != fps) {
            self.fps = fps
            if (capturer != nil) {
                let device = findCamera(position: facing)
                capturer.startCapture(with: device, format: findFormat(device: device), fps: fps)
            }
        }
    }

    /**
     * Starts camera capturing. This is an asynchronous operation which assumes acquiring the underlying camera device
     * and distributing camera's video among all [consumers](x-source-tag://MediaStream). This method returns a
     * `Promise` which resolves with no value (if the camera capturing starts successfully) or rejects with an `Error`
     * (if there is no permission to access the camera or if the camera was unplugged). If the camera capturing has
     * been already started, this method returns already resolved `Promise`.
     *
     * - Returns: The promise that either resolves with no value or rejects with an `Error`.
     *
     * - Tag: Camera.acquire
     */
    public func acquire() -> Promise<Void> {
        if (videoTrack != nil) {
            return Promise(())
        }
        if (AVCaptureDevice.authorizationStatus(for: .video) != .authorized) {
            return Promise(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Can't acquire camera: permission denied"]))
        }
        videoSource = peerConnectionFactory.videoSource()
        capturer = RTCCameraVideoCapturer(delegate: videoSource)
        let device = findCamera(position: facing)
        capturer.startCapture(with: device, format: findFormat(device: device), fps: fps)
        videoTrack = peerConnectionFactory.videoTrack(with: videoSource, trackId: UUID().uuidString)
        fireVideoTrack(videoTrack)
        return Promise(())
    }

    /**
     * Stops camera capturing. This is a synchronous operation which assumes revoking the previously distributed
     * camera's video and releasing the underlying camera device. The stopping is idempotent: the method does nothing
     * if the camera is not acquired.
     *
     * - Tag: Camera.release
     */
    public func release() {
        if (videoTrack != nil) {
            fireVideoTrack(nil)
            videoTrack = nil
            capturer.stopCapture()
            capturer = nil
            videoSource = nil
        }
    }

    public func addVideoConsumer(_ consumer: MediaStream) {
        if (autoAcquiring && consumers.count == 0) {
            acquire()
        }
        if (consumers.insert(consumer).inserted) {
            consumer.onVideoTrack(videoTrack)
        }
    }

    public func removeVideoConsumer(_ consumer: MediaStream) {
        if (consumers.remove(consumer) != nil) {
            consumer.onVideoTrack(nil)
        }
        if (autoAcquiring && consumers.count == 0) {
            release()
        }
    }

    private func fireVideoTrack(_ videoTrack: RTCVideoTrack!) {
        for consumer in consumers {
            consumer.onVideoTrack(videoTrack)
        }
    }

    private func findCamera(position: AVCaptureDevice.Position) -> AVCaptureDevice {
        let captureDevices = RTCCameraVideoCapturer.captureDevices()
        for device in captureDevices {
            if device.position == position {
                return device
            }
        }
        return captureDevices.first!
    }

    private func findFormat(device: AVCaptureDevice) -> AVCaptureDevice.Format {
        let supportedFormats = RTCCameraVideoCapturer.supportedFormats(for: device)
        for format in supportedFormats {
            let dimension: CMVideoDimensions = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
            if (width == dimension.width && height == dimension.height) {
                return format
            }
        }
        return supportedFormats[0]
    }

}
