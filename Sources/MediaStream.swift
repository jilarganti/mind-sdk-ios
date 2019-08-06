import WebRTC

public class MediaStream {

    public static func of(microphone: Microphone?, camera: Camera?) -> MediaStream {
        var audioTrack: RTCAudioTrack! = nil
        if let microphone = microphone {
            microphone.acquire()
            audioTrack = microphone.getAudioTrack()
        }
        var videoTrack: RTCVideoTrack! = nil
        if let camera = camera {
            camera.acquire()
            videoTrack = camera.getVideoTrack()
        }
        let stream = MediaStream(audioTrack: audioTrack, videoTrack: videoTrack)
        stream.onclose = {
            if let microphone = microphone {
                microphone.release()
            }
            if let camera = camera {
                camera.release()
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

    func getAudioTrack() -> RTCAudioTrack! {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        return audioTrack
    }

    func setAudioTrack(_ newAudioTrack: RTCAudioTrack!) {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        let oldAudioTrack = audioTrack
        if (newAudioTrack !== oldAudioTrack) {
            audioTrack = newAudioTrack
            for listener in listeners {
                (listener as! MediaStreamListener).onAudioTrackReplaced(newAudioTrack, oldAudioTrack)
            }
        }
    }

    func getVideoTrack() -> RTCVideoTrack!  {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        return videoTrack
    }

    func setVideoTrack(_ newVideoTrack: RTCVideoTrack!) {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        let oldVideoTrack = videoTrack
        if (newVideoTrack !== oldVideoTrack) {
            videoTrack = newVideoTrack
            for listener in listeners {
                (listener as! MediaStreamListener).onVideoTrackReplaced(newVideoTrack, oldVideoTrack)
            }
        }
    }

    func addListener(_ listener: MediaStreamListener) {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        listeners.insert(listener as! AnyHashable)
    }

    func removeListener(_ listener: MediaStreamListener) {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        listeners.remove(listener as! AnyHashable)
    }

}
