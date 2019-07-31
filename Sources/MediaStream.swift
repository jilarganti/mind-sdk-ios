import WebRTC

public class MediaStream {
    
    var onclose: (() -> Void) = {}

    private var listeners = Set<AnyHashable>()

    private var audioTrack: RTCAudioTrack!
    private var videoTrack: RTCVideoTrack!

    init() {
        self.audioTrack = nil
        self.videoTrack = nil
    }

    init(audioTrack: RTCAudioTrack, videoTrack: RTCVideoTrack) {
        self.audioTrack = audioTrack
        self.videoTrack = videoTrack
    }

    public func close() {
        setAudioTrack(nil)
        setVideoTrack(nil)
    }

    // TODO: synchronized
    func getAudioTrack() -> RTCAudioTrack! {
        return audioTrack
    }

    // TODO: synchronized
    func setAudioTrack(_ newAudioTrack: RTCAudioTrack!) {
        let oldAudioTrack = audioTrack;
        if (newAudioTrack !== oldAudioTrack) {
            audioTrack = newAudioTrack;
            for listener in listeners {
                (listener as! MediaStreamListener).onAudioTrackReplaced(newAudioTrack, oldAudioTrack);
            }
        }
    }

    // TODO: synchronized
    func getVideoTrack() -> RTCVideoTrack!  {
        return videoTrack;
    }

    // TODO: synchronized
    func setVideoTrack(_ newVideoTrack: RTCVideoTrack!) {
        let oldVideoTrack = videoTrack;
        if (newVideoTrack !== oldVideoTrack) {
            videoTrack = newVideoTrack;
            for listener in listeners {
                (listener as! MediaStreamListener).onVideoTrackReplaced(newVideoTrack, oldVideoTrack);
            }
        }
    }

    // TODO: synchronized
    func addListener(_ listener: MediaStreamListener) {
        listeners.insert(listener as! AnyHashable);
    }

    // TODO: synchronized
    func removeListener(_ listener: MediaStreamListener) {
        listeners.remove(listener as! AnyHashable);
    }

}
