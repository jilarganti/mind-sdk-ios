public protocol MediaStreamVideoSupplier {

    func addVideoConsumer(_ consumer: MediaStream)
    func removeVideoConsumer(_ consumer: MediaStream)

}
