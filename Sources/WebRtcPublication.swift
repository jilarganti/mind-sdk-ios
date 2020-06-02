import WebRTC

// Thread-Safety: any public method can be called on the main thread only
class WebRtcPublication: MediaStreamConsumer, Hashable {

    // Thread-Safety: immutable references to thread-safe objects
    private let publishURI: String
    private let unpublishURI: String

    // Thread-Safety: all methods of `context` except `executeOnMainThread` are accessed on the main thread only
    private let context: ConferenceContext

    // Thread-Safety: accessed on the main thread only
    private var pc: RTCPeerConnection!
    private var recoveryDelay:Int = 0
    private var recoveryWorkItem: DispatchWorkItem!
    private var httpPost: URLSessionDataTask!
    private var audioTransceiver: RTCRtpTransceiver!
    private var videoTransceiver: RTCRtpTransceiver!
    private var stream: MediaStream!

    init(_ context: ConferenceContext, _ mediaURI: String) {
        self.publishURI = mediaURI + "/publish"
        self.unpublishURI = mediaURI + "/unpublish"
        self.context = context
    }

    func getMediaStream() -> MediaStream! {
        return stream
    }

    func setMediaStream(_ stream: MediaStream!) {
        if (stream != nil && stream !== self.stream) {
            stream.acquire(self)
        }
        if (stream == nil || stream.isEmpty()) {
            abort()
            context.newHttpPost(unpublishURI, [:], { httpPost in self.httpPost = httpPost })
            recoveryDelay = 0
        } else {
            let recover: ((Error) -> Void) = { error in
                print("WebRTC publication to `\(self.publishURI)` will be recovered in \(self.recoveryDelay) seconds after a failure \(error)")
                self.abort()
                self.recoveryWorkItem = self.context.scheduleOnMainThread({ self.setMediaStream(self.stream) }, self.recoveryDelay * 1000)
                self.recoveryDelay = min(self.recoveryDelay + 1, 10)
            }
            if (pc == nil) {
                pc = MindSDK.createPeerConnection()
                let PC = pc
                pc.onIceGatheringStateChange = { iceGatheringState in
                    self.context.executeOnMainThread {
                        if (self.pc === PC) {
                            if (iceGatheringState == .complete && self.pc.localDescription != nil) {
                                let requestDTO = [ "type": "offer", "sdp": self.pc.localDescription!.description]
                                self.context.newHttpPost(self.publishURI, requestDTO, { httpPost in self.httpPost = httpPost }).then({ responseDTO in
                                    DispatchQueue.global(qos: .background).async {
                                        if (self.pc === PC) {
                                            let description = RTCSessionDescription(type: .answer, sdp: responseDTO["sdp"] as! String)
                                            self.pc.setRemoteDescription(description, completionHandler: { error in
                                                self.context.executeOnMainThread {
                                                    if (self.pc === PC) {
                                                        if let error = error {
                                                            recover(error)
                                                        }
                                                    }
                                                }
                                            })
                                        }
                                    }
                                }).catch({ error in
                                    if (self.pc === PC) {
                                        recover(error)
                                    }
                                })
                            }
                        }
                    }
                }
                pc.onConnectionStateChange = { connectionState in
                    self.context.executeOnMainThread {
                        if (self.pc === PC) {
                            switch (connectionState) {
                            case .connected:
                                self.recoveryDelay = 0
                            case .failed:
                                recover(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Connection failed"]))
                            default:
                                break
                            }
                        }
                    }
                }
                pc.onRenegotiationNeeded = {
                    self.context.executeOnMainThread {
                        if (self.pc === PC) {
                            self.pc.offer(for: RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil), completionHandler: { description, error in
                                DispatchQueue.global(qos: .background).async {
                                    if (self.pc === PC) {
                                        if let error = error {
                                            self.context.executeOnMainThread {
                                                recover(error)
                                            }
                                        } else {
                                            self.pc.setLocalDescription(description!, completionHandler: { error in
                                                self.context.executeOnMainThread {
                                                    if (self.pc === PC) {
                                                        if let error = error {
                                                            recover(error)
                                                        } else {
                                                            if (self.pc.iceGatheringState == .complete) {
                                                                self.pc.onIceGatheringStateChange(.complete)
                                                            }
                                                        }
                                                    }
                                                }
                                            })
                                        }
                                    }
                                }
                            })
                        }
                    }
                }
                let inactive = RTCRtpTransceiverInit()
                inactive.direction = .inactive
                audioTransceiver = pc.addTransceiver(of: .audio, init: inactive)
                videoTransceiver = pc.addTransceiver(of: .video, init: inactive)
            }
            audioTransceiver.sender.track = stream.getAudioTrack()
            audioTransceiver.direction = stream.getAudioTrack() != nil ? .sendOnly : .inactive
            videoTransceiver.sender.track = stream.getVideoTrack()
            videoTransceiver.direction = stream.getVideoTrack() != nil ? .sendOnly : .inactive
        }
        if (self.stream != nil && self.stream !== stream) {
            self.stream.release(self)
        }
        self.stream = stream
    }

    func onAudioTrackReplaced(_ newAudioTrack: RTCAudioTrack!, _ oldAudioTrack: RTCAudioTrack!) {
        setMediaStream(stream)
    }

    func onVideoTrackReplaced(_ newVideoTrack: RTCVideoTrack!, _ oldVideoTrack: RTCVideoTrack!) {
        setMediaStream(stream)
    }

    func destroy() {
        abort()
        recoveryDelay = 0
        if (stream != nil) {
            stream.release(self)
            stream = nil
        }
    }

    private func abort() {
        if (pc != nil) {
            let pc = self.pc!
            // We close PeerConnection on the background thread (i.e. out of the main thread) because it the closing could take significant amount of time (several hundreds ms).
            DispatchQueue.global(qos: .background).async { pc.close() }
            self.pc = nil
            audioTransceiver = nil
            videoTransceiver = nil
        }
        if (httpPost != nil) {
            httpPost.cancel()
            httpPost = nil
        }
        if (recoveryWorkItem != nil) {
            recoveryWorkItem.cancel()
            recoveryWorkItem = nil
        }
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(publishURI)
    }

    static func == (lhs: WebRtcPublication, rhs: WebRtcPublication) -> Bool {
        return lhs === rhs;
    }

}
