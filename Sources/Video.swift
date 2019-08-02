import Foundation
import WebRTC

public class Video: UIView, MediaStreamListener {

#if arch(arm64)
    private var videoView: RTCMTLVideoView!
#else
    private var videoView: RTCEAGLVideoView!
#endif

    private var stream: MediaStream!

    public override init(frame: CGRect) {
        super.init(frame: frame)
    #if arch(arm64)
        videoView = RTCMTLVideoView(frame: frame)
        videoView.videoContentMode = .scaleAspectFit
    #else
        videoView = RTCEAGLVideoView(frame: frame)
    #endif
        addSubview(videoView)
    }

    required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
        #if arch(arm64)
            videoView = RTCMTLVideoView(coder: aDecoder)!
            videoView.videoContentMode = .scaleAspectFit
        #else
            videoView = RTCEAGLVideoView(coder: aDecoder)!
        #endif
        addSubview(videoView)
    }
    
    /**
     * Sets {@code MediaStream} that should used as a source of audio and video for the {@code Video}. The {@code null}
     * value can be used for stopping playing previously set {@code MediaStream}.
     */
    public func setMediaStream(_ stream: MediaStream!) {
        if (self.stream != nil) {
            if (self.stream.getVideoTrack() != nil) {
                self.stream.getVideoTrack()?.remove(videoView)
            }
            if (self.stream.getAudioTrack() != nil) {
                self.stream.getAudioTrack()?.isEnabled = false
            }
            self.stream.removeListener(self)
        }
        if (stream == nil) {
            self.stream = nil
        } else {
            stream.addListener(self)
            if (stream.getVideoTrack() != nil) {
                stream.getVideoTrack()?.add(videoView)
            }
            if (stream.getAudioTrack() != nil) {
                stream.getAudioTrack()?.isEnabled = true
            }
            self.stream = stream
        }
    }

    public func onAudioTrackReplaced(_ newAudioTrack: RTCAudioTrack!, _ oldAudioTrack: RTCAudioTrack!) {
        DispatchQueue.main.async {
            if (oldAudioTrack != nil) {
                oldAudioTrack.isEnabled = false
            }
            if (newAudioTrack != nil) {
                newAudioTrack.isEnabled = true
            }
        }
    }

    public func onVideoTrackReplaced(_ newVideoTrack: RTCVideoTrack!, _ oldVideoTrack: RTCVideoTrack!) {
        DispatchQueue.main.async {
            if (oldVideoTrack != nil) {
                oldVideoTrack.remove(self.videoView)
            }
            if (newVideoTrack != nil) {
                newVideoTrack.add(self.videoView)
            }
        }
    }

}
