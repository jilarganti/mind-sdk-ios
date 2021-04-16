public protocol MediaStreamAudioConsumer {

    func onAudioBuffer(_ audioBuffer: MediaStreamAudioBuffer!, _ supplier: MediaStream)

}
