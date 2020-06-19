import WebRTC

public protocol MediaStreamAudioConsumer {

    func onAudioTrack(_ audioTrack: RTCAudioTrack!)

}
