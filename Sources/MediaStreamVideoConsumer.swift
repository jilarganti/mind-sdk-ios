public protocol MediaStreamVideoConsumer {

    func onVideoBuffer(_ videoBuffer: MediaStreamVideoBuffer!, _ supplier: MediaStream)

}
