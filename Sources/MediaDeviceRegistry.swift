@available(*, deprecated)
public class MediaDeviceRegistry {

    private let frontCamera: Camera
    private let backCamera: Camera
    private let microphone: Microphone

    init(frontCamera: Camera, backCamera: Camera, microphone: Microphone ) {
        self.frontCamera = frontCamera
        self.backCamera = backCamera
        self.microphone = microphone
    }

    @available(*, deprecated, message: "Use MindSDK.getCamera instead")
    public func getFrontCamera() -> Camera {
        return frontCamera
    }

    @available(*, deprecated, message: "Use MindSDK.getCamera instead")
    public func getBackCamera() -> Camera {
        return backCamera
    }

    @available(*, deprecated, message: "Use MindSDK.getMicrophone instead")
    public func getMicrophone() -> Microphone {
        return microphone
    }

}
