import Foundation

public struct StreamingMode {
    let video: Bool;
    let audio: Bool;

    public init(video: Bool, audio: Bool) {
        self.video = video
        self.audio = audio
    }
}
