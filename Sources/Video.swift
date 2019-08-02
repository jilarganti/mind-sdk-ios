import Foundation
import WebRTC

public class Video: UIView, RTCVideoViewDelegate, MediaStreamListener {

#if arch(arm64)
    private var videoView: RTCMTLVideoView!
#else
    private var videoView: RTCEAGLVideoView!
#endif

    private var videoSize: CGSize = CGSize.zero
    private var stream: MediaStream!

    public override init(frame: CGRect) {
        super.init(frame: frame)
    #if arch(arm64)
        videoView = RTCMTLVideoView(frame: frame)
        videoView.delegate = self
        videoView.videoContentMode = .scaleAspectFit
    #else
        videoView = RTCEAGLVideoView(frame: frame)
        videoView.delegate = self
    #endif
        addSubview(videoView)
    }

    required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
    #if arch(arm64)
        videoView = RTCMTLVideoView(coder: aDecoder)!
        videoView.delegate = self
        videoView.videoContentMode = .scaleAspectFit
    #else
        videoView = RTCEAGLVideoView(coder: aDecoder)!
        videoView.delegate = self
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
                videoSize = CGSize.zero
                setNeedsLayout()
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
                self.videoSize = CGSize.zero
                self.setNeedsLayout()
            }
            if (newVideoTrack != nil) {
                newVideoTrack.add(self.videoView)
            }
        }
    }

    public func videoView(_ videoView: RTCVideoRenderer, didChangeVideoSize size: CGSize) {
        if (self.videoView === videoView) {
            videoSize = size
            setNeedsLayout()
        }
    }

    public override func layoutSubviews() {
        if (videoSize == CGSize.zero) {
            videoView.isHidden = true
        } else {
        #if arch(arm64)
            videoView.frame = CGRect(x: 0, y: 0, width: frame.width, height: frame.height) // FIXME: We can't use `videoView.frame = self.view` because somehow `self.frame.y` is 20...
        #else
            videoView.frame = AVMakeRect(aspectRatio: videoSize, insideRect: bounds)
            videoView.center = CGPoint(x: bounds.midX, y: bounds.midY)
        #endif
            videoView.isHidden = false
        }
    }

}
