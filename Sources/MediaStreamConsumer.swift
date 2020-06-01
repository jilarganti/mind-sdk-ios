import WebRTC

public protocol MediaStreamConsumer {

    func onAudioTrackReplaced(_ newAudioTrack: RTCAudioTrack!, _ oldAudioTrack: RTCAudioTrack!) -> Void
    func onVideoTrackReplaced(_ newVideoTrack: RTCVideoTrack!, _ oldVideoTrack: RTCVideoTrack!) -> Void

}
