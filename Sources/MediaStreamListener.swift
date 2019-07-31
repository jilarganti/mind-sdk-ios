import WebRTC

public protocol MediaStreamListener {

    func onAudioTrackReplaced(_ newAudioTrack: RTCAudioTrack!, _ oldAudioTrack: RTCAudioTrack!) -> Void
    func onVideoTrackReplaced(_ newVideoTrack: RTCVideoTrack!, _ oldVideoTrack: RTCVideoTrack!) -> Void

}
