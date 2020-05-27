import AVFoundation
import WebRTC

public class Camera {

    private let peerConnectionFactory: RTCPeerConnectionFactory

    private var videoSource: RTCVideoSource!
    private var capturer: RTCCameraVideoCapturer!
    private var videoTrack: RTCVideoTrack!

    private var facing: AVCaptureDevice.Position = .front
    private var width: Int32 = 640
    private var height: Int32 = 480
    private var fps: Int = 30

    private var acquisitions: Int = 0

    init(_ peerConnectionFactory: RTCPeerConnectionFactory) {
        self.peerConnectionFactory = peerConnectionFactory
    }

    init(_ peerConnectionFactory: RTCPeerConnectionFactory, _ facing: AVCaptureDevice.Position) {
        self.peerConnectionFactory = peerConnectionFactory
        self.facing = facing
    }

    public func set(facing: AVCaptureDevice.Position) {
        if (facing == .unspecified) {
            preconditionFailure("Invalid facing value: \(facing)")
        }
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        if (self.facing != facing) {
            self.facing = facing
            if (acquisitions > 0) {
                let device = findCamera(position: facing)
                capturer.startCapture(with: device, format: findFormat(device: device), fps: fps)
            }
        }
    }

    public func set(width: Int32, height: Int32) {
        if (width <= 0) {
            preconditionFailure("Invalid width value: \(width)")
        }
        if (height <= 0) {
            preconditionFailure("Invalid height value: \(height)")
        }
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        if (self.width != width || self.height != height) {
            self.width = width
            self.height = height
            if (acquisitions > 0) {
                let device = findCamera(position: facing)
                capturer.startCapture(with: device, format: findFormat(device: device), fps: fps)
            }
        }
    }

    public func set(fps: Int) {
        if (fps <= 0) {
            preconditionFailure("Invalid fps value: \(fps)")
        }
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        if (self.fps != fps) {
            self.fps = fps
            if (acquisitions > 0) {
                let device = findCamera(position: facing)
                capturer.startCapture(with: device, format: findFormat(device: device), fps: fps)
            }
        }
    }

    func acquire() {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        if (acquisitions == 0) {
            if (AVCaptureDevice.authorizationStatus(for: .video) == .authorized) {
                videoSource = peerConnectionFactory.videoSource()
                capturer = RTCCameraVideoCapturer(delegate: videoSource)
                let device = findCamera(position: facing)
                capturer.startCapture(with: device, format: findFormat(device: device), fps: fps)
                videoTrack = peerConnectionFactory.videoTrack(with: videoSource, trackId: UUID().uuidString)
            }

        }
        acquisitions += 1
    }

    func release() {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        precondition(acquisitions > 0, "Camera should be acquired first")
        acquisitions -= 1
        if (acquisitions == 0) {
            if (videoTrack != nil) {
                videoTrack  = nil // TODO: Is it enough for disposing the object
                capturer.stopCapture()
                videoSource = nil // TODO: Is it enough for disposing the object
            }
        }
    }

    func getVideoTrack() -> RTCVideoTrack! {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        return videoTrack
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
