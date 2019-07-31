public class MediaDeviceRegistry {
    
    private let frontCamera: Camera
    private let backCamera: Camera
    private let microphone: Microphone
    
    init(frontCamera: Camera, backCamera: Camera, microphone: Microphone ) {
        self.frontCamera = frontCamera;
        self.backCamera = backCamera;
        self.microphone = microphone;
    }

    public func getFrontCamera() -> Camera {
        return frontCamera;
    }

    public func getBackCamera() -> Camera {
        return backCamera;
    }
    
    public func getMicrophone() -> Microphone {
        return microphone;
    }

}
