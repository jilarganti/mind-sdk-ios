import WebRTC

public class MediaStreamAudioBuffer {

    private let track: RTCAudioTrack

    init(_ track: RTCAudioTrack) {
        self.track = track
    }

    func getTrack() -> RTCAudioTrack {
        return self.track
    }

}
