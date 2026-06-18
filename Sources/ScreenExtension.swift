import Foundation
import Network
import ReplayKit

/**
 * ***
 * The `ScreenExtension` class helps the [Screen](x-source-tag://Screen) class capture the content of the screen of
 * the iOS device. The `Screen` class can't access the device screen directly because iOS applications operate within
 * a sandbox that restricts access to content outside their own rendering context. That's why to enable screen
 * capturing with the `Screen` class, you must set the `ScreenExtension` class as the
 * [principal class](https://developer.apple.com/documentation/BundleResources/Information-Property-List/NSExtension/NSExtensionPrincipalClass)
 * for a [Broadcast Upload Extension](https://developer.apple.com/documentation/technologyoverviews/app-extensions)
 * target of your XCode project. The `ScreenExtension` class will capture raw video frames and push them across a
 * shared [App Group](https://developer.apple.com/documentation/Xcode/configuring-app-groups) to the `Screen` class.
 * The identifier of that App Group must be specified with the `MindSDKAppGroup` key in the information property list
 * (in the `Info.plist` file) of the extension target.
 *
 * - Tag: ScreenExtension
*/
public class ScreenExtension: RPBroadcastSampleHandler {

    struct FrameHeader {
        var width: Int
        var height: Int
        var pixelFormat: UInt32
        var yPlaneSize: Int
        var uvPlaneSize: Int
        var orientation: UInt32
        var pts: Int64
    }

    private let socketPath: String
    private var connection: NWConnection?
    private var frameRequested: Bool = false
    private var lastSentFramePts: CMTime = .zero
    private var maxArea: Int = Int.max
    private var maxFps: Int = Int.max
    private let ciContext = CIContext(options: [.cacheIntermediates: false]) // Disabling `cacheIntermediates` saves memory since we are streaming
    private var bufferPool: CVPixelBufferPool?

    override init() {
        guard let appGroupId = Bundle.main.object(forInfoDictionaryKey: "MindSDKAppGroup") as? String else {
            preconditionFailure("Can't find 'MindSDKAppGroup' key in the information property list")
        }
        guard let appGroupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupId) else {
            preconditionFailure("App Group '\(appGroupId)' doesn't exist")
        }
        self.socketPath = appGroupURL.appendingPathComponent("screen.socket").path
        super.init()
    }

    public override func broadcastStarted(withSetupInfo setupInfo: [String : NSObject]?) {
        let endpoint = NWEndpoint.unix(path: socketPath)
        connection = NWConnection(to: endpoint, using: .tcp)
        connection?.stateUpdateHandler = { [weak self] state in
            guard let self = self else { return }
            if (state == .ready) {
                receiveFrameRequest()
            }
        }
        connection?.start(queue: .main)
    }

    public override func broadcastFinished() {
        connection?.cancel()
        connection = nil
        frameRequested = false
    }

    public override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
        if sampleBufferType == .video {
            if (frameRequested) {
                let framePts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
                if (CMTimeGetSeconds(CMTimeSubtract(framePts, lastSentFramePts)) >= (1.0 / Double(maxFps))) {
                    lastSentFramePts = framePts
                    autoreleasepool {
                        if let data = serializeFrame(sampleBuffer) {
                            connection?.send(content: withUnsafeBytes(of: data.count) { Data($0) }, completion: .contentProcessed { error in
                                if (error != nil) {
                                    self.finishBroadcastWithError(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Explicit termination"]))
                                }
                            })
                            connection?.send(content: data, completion: .contentProcessed { error in
                                if (error != nil) {
                                    self.finishBroadcastWithError(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Explicit termination"]))
                                }
                            })
                        }
                    }
                }
            }
        }
    }

    private func receiveFrameRequest() {
        connection?.receive(minimumIncompleteLength: MemoryLayout<Int>.size * 2, maximumLength: MemoryLayout<Int>.size * 2) { [weak self] data, _, isComplete, error in
            guard let self = self else { return }
            if error != nil || isComplete {
                self.finishBroadcastWithError(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Explicit termination"]))
                return
            }
            self.receiveFrameRequest()
            if let data = data, !data.isEmpty, data.count == MemoryLayout<Int>.size * 2 {
                let (maxArea, maxFps) = data.withUnsafeBytes { ($0.load(fromByteOffset: 0, as: Int.self), $0.load(fromByteOffset: MemoryLayout<Int>.size, as: Int.self)) }
                if (self.maxArea != maxArea) {
                    self.bufferPool = nil
                }
                self.maxArea = maxArea
                self.maxFps = maxFps
                self.frameRequested = true
            }
        }
    }

    private func serializeFrame(_ frame: CMSampleBuffer) -> Data? {
        let pixelBuffer: CVPixelBuffer? = CMSampleBufferGetImageBuffer(frame)
        guard var pixelBuffer = pixelBuffer else { return nil }
        guard CVPixelBufferIsPlanar(pixelBuffer), CVPixelBufferGetPlaneCount(pixelBuffer) == 2 else { return nil }
        var width = CVPixelBufferGetWidth(pixelBuffer)
        var height = CVPixelBufferGetHeight(pixelBuffer)
        let area = width * height
        if (area > maxArea) {
            let scale = sqrt(Double(maxArea) / Double(area))
            let scaleWidth = Int(Double(width) * scale) / 2 * 2
            let scaleHeight = Int(Double(height) * scale) / 2 * 2
            let scaleX = CGFloat(scaleWidth) / CGFloat(width)
            let scaleY = CGFloat(scaleHeight) / CGFloat(height)
            if bufferPool == nil {
                let bufferAttributes: [String: Any] = [
                    kCVPixelBufferPixelFormatTypeKey as String: CVPixelBufferGetPixelFormatType(pixelBuffer),
                    kCVPixelBufferWidthKey as String: scaleWidth,
                    kCVPixelBufferHeightKey as String: scaleHeight,
                    kCVPixelBufferIOSurfacePropertiesKey as String: [:] // Critical for Metal/GPU acceleration
                ]
                CVPixelBufferPoolCreate(kCFAllocatorDefault, [ kCVPixelBufferPoolMinimumBufferCountKey as String: 3 ] as CFDictionary, bufferAttributes as CFDictionary, &bufferPool)
            }
            guard let bufferPool = bufferPool else { return nil }
            var scaledPixelBuffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, bufferPool, &scaledPixelBuffer)
            guard let scaledPixelBuffer = scaledPixelBuffer else { return nil }
            let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
            ciContext.render(ciImage.transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY)), to: scaledPixelBuffer)
            width = CVPixelBufferGetWidth(scaledPixelBuffer)
            height = CVPixelBufferGetHeight(scaledPixelBuffer)
            pixelBuffer = scaledPixelBuffer
        }
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        let pixelFormat = CVPixelBufferGetPixelFormatType(pixelBuffer)
        let yPlaneSize = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0) * CVPixelBufferGetHeightOfPlane(pixelBuffer, 0)
        let uvPlaneSize = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 1) * CVPixelBufferGetHeightOfPlane(pixelBuffer, 1)
        let orientation = (CMGetAttachment(frame, key: RPVideoSampleOrientationKey as CFString, attachmentModeOut: nil) as? NSNumber)?.uint32Value ?? 1
        let pts = Int64(CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(frame)) * 1_000_000_000)
        var header = FrameHeader(width: width, height: height, pixelFormat: pixelFormat, yPlaneSize: yPlaneSize, uvPlaneSize: uvPlaneSize, orientation: orientation, pts: pts)
        guard let yPlaneBaseAddress = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0) else { return nil }
        guard let uvPlaneBaseAddress = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 1) else { return nil }
        var data = Data(count: (MemoryLayout<FrameHeader>.size) + Int(yPlaneSize) + Int(uvPlaneSize))
        data.withUnsafeMutableBytes { data in
            guard let dataBaseAddress = data.baseAddress else { return }
            withUnsafeBytes(of: &header) { header in
                guard let headerBaseddress = header.baseAddress else { return }
                memcpy(dataBaseAddress, headerBaseddress, MemoryLayout<FrameHeader>.size)
                memcpy(dataBaseAddress.advanced(by: MemoryLayout<FrameHeader>.size), yPlaneBaseAddress, Int(yPlaneSize))
                memcpy(dataBaseAddress.advanced(by: MemoryLayout<FrameHeader>.size + Int(yPlaneSize)), uvPlaneBaseAddress, Int(uvPlaneSize))
            }
        }
        return data
    }

}
