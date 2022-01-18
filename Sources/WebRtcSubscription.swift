import WebRTC

class WebRtcSubscription {

    private var audioTransceiver: RTCRtpTransceiver!
    private var videoTransceiver: RTCRtpTransceiver!
    private var audioConsumer: MediaStream!
    private var videoConsumer: MediaStream!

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

    func getAudioConsumer() -> MediaStream! {
        return audioConsumer
    }

    func setAudioConsumer(_ audioConsumer: MediaStream!) {
        self.audioConsumer = audioConsumer
    }

    func getVideoConsumer() -> MediaStream! {
        return videoConsumer
    }

    func setVideoConsumer(_ videoConsumer: MediaStream!) {
        self.videoConsumer = videoConsumer
    }

}
