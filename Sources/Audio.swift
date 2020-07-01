import Foundation
import WebRTC

public class Audio: MediaStreamAudioConsumer {

    private var stream: MediaStream!

    /**
     * Sets {@code MediaStream} that should used as a source of audio for the {@code Audio}. The `nil`
     * value can be used for stopping playing previously set {@code MediaStream}.
     */
    public func setMediaStream(_ stream: MediaStream!) {
        if (self.stream !== stream) {
            if (self.stream != nil) {
                self.stream.removeAudioConsumer(self)
            }
            if (stream != nil) {
                stream.addAudioConsumer(self)
            }
            self.stream = stream
        }
    }

    public func onAudioTrack(_ audioTrack: RTCAudioTrack!) {}

}
