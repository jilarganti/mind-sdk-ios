import Foundation
import WebRTC

public class Video: UIView, MediaStreamListener {
    
    private var videoView: UIView!
    private var videoViewSize: CGSize!
    private var stream: MediaStream!
    
    public override init(frame: CGRect) {
        videoViewSize = CGSize.zero
        super.init(frame: frame)
        #if arch(arm64)
            let videoView = RTCMTLVideoView(frame: frame)
            self.videoView = videoView
            videoView.videoContentMode = .scaleAspectFit
        #else
            let videoView = RTCEAGLVideoView(frame: frame)
            self.videoView = videoView
        #endif
        addSubview(videoView)
        backgroundColor = UIColor.yellow // TODO: Remove...
    }

    required init?(coder aDecoder: NSCoder) {
        videoViewSize = CGSize.zero
        super.init(coder: aDecoder)
        #if arch(arm64)
            let videoView = RTCMTLVideoView(coder: aDecoder)!
            self.videoView = videoView
            videoView.videoContentMode = .scaleAspectFit
        #else
            let videoView = RTCEAGLVideoView(coder: aDecoder)!
            self.videoView = videoView
        #endif
        addSubview(videoView)
        backgroundColor = UIColor.yellow // TODO: Remove...
    }
    
    /**
     * Sets {@code MediaStream} that should used as a source of audio and video for the {@code Video}. The {@code null}
     * value can be used for stopping playing previously set {@code MediaStream}.
     */
    public func setMediaStream(_ stream: MediaStream!) {
        if (self.stream != nil) {
            if (self.stream.getVideoTrack() != nil) {
                self.stream.getVideoTrack()?.remove(videoView as! RTCVideoRenderer)
            }
            if (self.stream.getAudioTrack() != nil) {
                self.stream.getAudioTrack()?.isEnabled = false
            }
            self.stream.removeListener(self)
        }
        if (stream == nil) {
            self.stream = nil
        } else {
            if (self.stream == nil) {
            }
            stream.addListener(self)
            if (stream.getVideoTrack() != nil) {
                stream.getVideoTrack()?.add(videoView as! RTCVideoRenderer)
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
                oldVideoTrack.remove(self.videoView as! RTCVideoRenderer)
            }
            if (newVideoTrack != nil) {
                newVideoTrack.add(self.videoView as! RTCVideoRenderer)
            }
        }
    }

}
