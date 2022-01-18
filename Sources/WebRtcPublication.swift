import WebRTC

class WebRtcPublication {

    private var audioTransceiver: RTCRtpTransceiver!
    private var videoTransceiver: RTCRtpTransceiver!
    private var audioBuffer: MediaStreamAudioBuffer!
    private var videoBuffer: MediaStreamVideoBuffer!
    private var stream: MediaStream!

    func getAudioTransceiver() -> RTCRtpTransceiver! {
        return audioTransceiver
    }

    func setAudioTransceiver(_ audioTransceiver: RTCRtpTransceiver!) {
        self.audioTransceiver = audioTransceiver
    }

    func getVideoTransceiver() -> RTCRtpTransceiver! {
        return videoTransceiver
    }

    func setVideoTransceiver(_ videoTransceiver: RTCRtpTransceiver!) {
        self.videoTransceiver = videoTransceiver
    }

    func getAudioBuffer() -> MediaStreamAudioBuffer! {
        return audioBuffer
    }

    func setAudioBuffer(_ audioBuffer: MediaStreamAudioBuffer!) {
        self.audioBuffer = audioBuffer
    }

    func getVideoBuffer() -> MediaStreamVideoBuffer! {
        return videoBuffer
    }

    func setVideoBuffer(_ videoBuffer: MediaStreamVideoBuffer!) {
        self.videoBuffer = videoBuffer
    }

    func getStream() -> MediaStream! {
        return stream
    }

    func setStream(_ stream: MediaStream!) {
        self.stream = stream
    }

}
