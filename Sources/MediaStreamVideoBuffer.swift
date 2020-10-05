import WebRTC

public class MediaStreamVideoBuffer {

    private let track: RTCVideoTrack
    private let remote: Bool

    init(_ track: RTCVideoTrack, _ remote: Bool) {
        self.track = track
        self.remote = remote
    }

    func getTrack() -> RTCVideoTrack {
        return self.track
    }

    func isRemote() -> Bool {
        return self.remote
    }

}
