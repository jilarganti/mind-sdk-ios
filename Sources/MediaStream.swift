import WebRTC

public class MediaStream {
    
    public static func of(microphone: Microphone?, camera: Camera?) -> MediaStream {
        var audioTrack: RTCAudioTrack! = nil
        if let microphone = microphone {
            microphone.acquire()
            audioTrack = try! microphone.getAudioTrack()
        }
        var videoTrack: RTCVideoTrack! = nil
        if let camera = camera {
            camera.acquire()
            videoTrack = try! camera.getVideoTrack()
        }
        let stream = MediaStream(audioTrack: audioTrack, videoTrack: videoTrack)
        stream.onclose = {
            if let microphone = microphone {
                try! microphone.release();
            }
            if let camera = camera {
                try! camera.release();
            }
        }
        return stream
    }

    var onclose: (() -> Void) = {}

    private var listeners = Set<AnyHashable>()

    private var audioTrack: RTCAudioTrack!
    private var videoTrack: RTCVideoTrack!

    init() {
        self.audioTrack = nil
        self.videoTrack = nil
    }

    init(audioTrack: RTCAudioTrack!, videoTrack: RTCVideoTrack!) {
        self.audioTrack = audioTrack
        self.videoTrack = videoTrack
    }

    public func close() {
        setAudioTrack(nil)
        setVideoTrack(nil)
        onclose()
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
