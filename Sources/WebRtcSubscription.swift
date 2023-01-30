import WebRTC

class WebRtcSubscription {

    private let type: RTCRtpMediaType
    private var transceiver: RTCRtpTransceiver!
    private var consumer: MediaStream!

    init(_ type: RTCRtpMediaType) {
        self.type = type
    }

    func getType() -> RTCRtpMediaType {
        return type
    }

    func getTransceiver() -> RTCRtpTransceiver! {
        return transceiver
    }

    func setTransceiver(_ transceiver: RTCRtpTransceiver!) {
        self.transceiver = transceiver
    }

    func getConsumer() -> MediaStream! {
        return consumer
    }

    func setConsumer(_ consumer: MediaStream!) {
        self.consumer = consumer
    }

}
