import WebRTC

public class MediaStreamSupplier {

    private var streams = Set<MediaStream>()

    private let supplyingAudio: Bool
    private let supplyingVideo: Bool

    init(_ supplyingAudio: Bool, _ supplyingVideo: Bool) {
        self.supplyingAudio = supplyingAudio
        self.supplyingVideo = supplyingVideo
    }

    func acquire() -> Void {
        preconditionFailure("Abstract acquire should be implemented")
    }

    func release() -> Void {
        preconditionFailure("Abstract release should be implemented")
    }

    func getAudioTrack() -> RTCAudioTrack! {
        preconditionFailure("Unsupported operation")
    }

    func getVideoTrack() -> RTCVideoTrack! {
        preconditionFailure("Unsupported operation")
    }

    func isSupplyingAudio() -> Bool {
        return supplyingAudio
    }

    func isSupplyingVideo() -> Bool {
        return supplyingVideo
    }

    func addMediaStream(_ stream: MediaStream) {
        if (streams.count == 0) {
            acquire()
        }
        if (streams.insert(stream).inserted) {
            if (supplyingAudio) {
                stream.setAudioTrack(getAudioTrack())
            }
            if (supplyingVideo) {
                stream.setVideoTrack(getVideoTrack())
            }
        }
    }

    func removeMediaStream(_ stream: MediaStream) {
        if (streams.remove(stream) != nil) {
            if (supplyingAudio) {
                stream.setAudioTrack(nil)
            }
            if (supplyingVideo) {
                stream.setVideoTrack(nil)
            }
        }
        if (streams.count == 0) {
            release()
        }
    }

    func fireAudioTrack(_ audioTrack: RTCAudioTrack!) {
        for stream in streams {
            stream.setAudioTrack(audioTrack)
        }
    }

    func fireVideoTrack(_ videoTrack: RTCVideoTrack!) {
        for stream in streams {
            stream.setVideoTrack(videoTrack)
        }
    }

}
