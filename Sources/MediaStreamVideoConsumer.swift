import WebRTC

public protocol MediaStreamVideoConsumer {

    func onVideoTrack(_ videoTrack: RTCVideoTrack!)

}
