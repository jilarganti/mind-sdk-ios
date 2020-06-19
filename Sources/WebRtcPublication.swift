import WebRTC

// Thread-Safety: any public method can be called on the main thread only
class WebRtcPublication: MediaStreamAudioConsumer, MediaStreamVideoConsumer, Hashable {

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
    private var audioTrack: RTCAudioTrack!
    private var videoTrack: RTCVideoTrack!
    private var stream: MediaStream!
    private var destroyed: Bool = false

    init(_ context: ConferenceContext, _ mediaURI: String) {
        self.publishURI = mediaURI + "/publish"
        self.unpublishURI = mediaURI + "/unpublish"
        self.context = context
    }

    func getMediaStream() -> MediaStream! {
        return stream
    }

    func setMediaStream(_ stream: MediaStream!) {
        if (destroyed) {
            preconditionFailure("WebRTC publication to `" + publishURI + "` has been already destroyed")
        }
        if (self.stream !== stream) {
            if (self.stream != nil) {
                self.stream.removeAudioConsumer(self)
                self.stream.removeVideoConsumer(self)
            }
            if (stream != nil) {
                stream.addAudioConsumer(self)
                stream.addVideoConsumer(self)
            }
            self.stream = stream
        }
    }

    func hasAudioTrack() -> Bool {
        return audioTrack != nil
    }

    func hasVideoTrack() -> Bool {
        return videoTrack != nil
    }

    func destroy() {
        destroyed = true
        release()
        audioTrack = nil
        videoTrack = nil
        if (stream != nil) {
            stream.removeAudioConsumer(self)
            stream.removeVideoConsumer(self)
            stream = nil
        }
    }

    func onAudioTrack(_ audioTrack: RTCAudioTrack!) {
        if (!destroyed) {
            if (self.audioTrack !== audioTrack) {
                self.audioTrack = audioTrack
                if (self.audioTrack != nil || self.videoTrack != nil) {
                    acquire()
                } else {
                    release()
                }
            }
        }
    }

    func onVideoTrack(_ videoTrack: RTCVideoTrack!) {
        if (!destroyed) {
            if (self.videoTrack !== videoTrack) {
                self.videoTrack = videoTrack
                if (self.videoTrack != nil || self.audioTrack != nil) {
                    acquire()
                } else {
                    release()
                }
            }
        }
    }

    private func acquire() {
        let recover: ((Error) -> Void) = { error in
            print("WebRTC publication to `\(self.publishURI)` will be recovered in \(self.recoveryDelay) seconds after a failure \(error)")
            self.abort()
            self.recoveryWorkItem = self.context.scheduleOnMainThread({ self.acquire() }, self.recoveryDelay * 1000)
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
        audioTransceiver.sender.track = audioTrack
        audioTransceiver.direction = audioTrack != nil ? .sendOnly : .inactive
        videoTransceiver.sender.track = videoTrack
        videoTransceiver.direction = videoTrack != nil ? .sendOnly : .inactive
    }

    private func release() {
        abort()
        if (!destroyed) {
            context.newHttpPost(unpublishURI, [:], { httpPost in self.httpPost = httpPost })
        }
        recoveryDelay = 0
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
        return lhs === rhs
    }

}
