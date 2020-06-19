import AVFoundation
import WebRTC

// Thread-Safety: any method can be called on the main thread only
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
        if (self.facing != facing) {
            self.facing = facing
            if (capturer != nil) {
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
        if (self.width != width || self.height != height) {
            self.width = width
            self.height = height
            if (capturer != nil) {
                let device = findCamera(position: facing)
                capturer.startCapture(with: device, format: findFormat(device: device), fps: fps)
            }
        }
    }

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

    func acquire() {
        if (AVCaptureDevice.authorizationStatus(for: .video) == .authorized) {
            if (capturer == nil) {
                videoSource = peerConnectionFactory.videoSource()
                capturer = RTCCameraVideoCapturer(delegate: videoSource)
                let device = findCamera(position: facing)
                capturer.startCapture(with: device, format: findFormat(device: device), fps: fps)
                videoTrack = peerConnectionFactory.videoTrack(with: videoSource, trackId: UUID().uuidString)
                fireVideoTrack(videoTrack)
            }
        }
    }

    func release() {
        if (videoTrack != nil) {
            fireVideoTrack(nil)
            videoTrack = nil
            capturer.stopCapture()
            capturer = nil
            videoSource = nil
        }
    }

    public func addVideoConsumer(_ consumer: MediaStream) {
        if (consumers.count == 0) {
            acquire()
        }
        if (consumers.insert(consumer).inserted) {
            consumer.setVideoTrack(videoTrack)
        }
    }

    public func removeVideoConsumer(_ consumer: MediaStream) {
        if (consumers.remove(consumer) != nil) {
            consumer.setVideoTrack(nil)
        }
        if (consumers.count == 0) {
            release()
        }
    }

    private func fireVideoTrack(_ videoTrack: RTCVideoTrack!) {
        for consumer in consumers {
            consumer.setVideoTrack(videoTrack)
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
