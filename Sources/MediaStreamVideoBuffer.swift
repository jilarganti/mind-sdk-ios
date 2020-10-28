import WebRTC

public class MediaStreamVideoBuffer {

    private let track: RTCVideoTrack
    private let remote: Bool
    private let bitrate: Int
    private let adaptivity: Int
    private let scale: Double

    init(_ track: RTCVideoTrack, _ remote: Bool, _ bitrate: Int, _ adaptivity: Int, _ scale: Double) {
        self.track = track
        self.remote = remote
        self.bitrate = bitrate
        self.adaptivity = adaptivity
        self.scale = scale
    }

    func getTrack() -> RTCVideoTrack {
        return self.track
    }

    func isRemote() -> Bool {
        return self.remote
    }

    func getBitrate() -> Int {
        return self.bitrate
    }

    func getAdaptivity() -> Int {
        return self.adaptivity
    }

    func getScale() -> Double {
        return self.scale
    }

}
