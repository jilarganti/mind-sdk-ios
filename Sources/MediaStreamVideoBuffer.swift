import WebRTC

public class MediaStreamVideoBuffer {

    private let track: RTCVideoTrack

    init(_ track: RTCVideoTrack) {
        self.track = track
    }

    func getTrack() -> RTCVideoTrack {
        return self.track
    }

}
