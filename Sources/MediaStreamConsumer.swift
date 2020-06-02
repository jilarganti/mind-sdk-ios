import WebRTC

public protocol MediaStreamConsumer {

    func onMediaStreamChanged(_ stream: MediaStream)

}
