public protocol MediaStreamAudioSupplier {

    func addAudioConsumer(_ consumer: MediaStream)
    func removeAudioConsumer(_ consumer: MediaStream)

}
