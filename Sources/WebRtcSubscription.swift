import WebRTC

// Thread-Safety: any public method can be called on the main thread only
class WebRtcSubscription {

    // Thread-Safety: immutable references to thread-safe objects
    private let mediaStream: MediaStream
    private let subscribeURI: String

    // Thread-Safety: all methods of `context` except `executeOnMainThread` are accessed on the main thread only
    private let context: ConferenceContext

    // Thread-Safety: accessed on the main thread only
    private var pc: RTCPeerConnection!
    private var recoveryDelay:Int = 0
    private var recoveryWorkItem: DispatchWorkItem!
    private var httpPost: URLSessionDataTask!
    private var audioTransceiver: RTCRtpTransceiver!
    private var videoTransceiver: RTCRtpTransceiver!
    private var mode: StreamingMode

    init(_ context: ConferenceContext, _ mediaURI: String) {
        self.subscribeURI = mediaURI + "/subscribe"
        self.context = context
        self.mode = StreamingMode(false, false)
        self.mediaStream = MediaStream()
        self.mediaStream.onclose = {
            context.executeOnMainThread {
                self.close()
            }
        }
    }

    func getMediaStream() -> MediaStream {
        return self.mediaStream
    }

    func getMode() -> StreamingMode {
        return mode
    }

    func open(_ mode: StreamingMode) {
        self.mode = mode
        let recover: ((Error) -> Void) = { error in
            print("WebRTC subscription to `\(self.subscribeURI)` will be recovered in \(self.recoveryDelay) seconds after a failure \(error)")
            self.abort()
            self.recoveryWorkItem = self.context.scheduleOnMainThread({ self.open(self.mode) }, self.recoveryDelay * 1000)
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
                            self.context.newHttpPost(self.subscribeURI, requestDTO, { httpPost in self.httpPost = httpPost }).then({ responseDTO in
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
        if (mode.isAudio()) {
            audioTransceiver.direction = .recvOnly
            audioTransceiver.receiver.track!.isEnabled = false
            mediaStream.setAudioTrack(audioTransceiver.receiver.track as! RTCAudioTrack)
        } else {
            audioTransceiver.direction = .inactive
            mediaStream.setAudioTrack(nil)
        }
        if (mode.isVideo()) {
            videoTransceiver.direction = .recvOnly
            mediaStream.setVideoTrack(videoTransceiver.receiver.track as! RTCVideoTrack)
        } else {
            videoTransceiver.direction = .inactive
            mediaStream.setVideoTrack(nil)
        }
    }

    func close() {
        mode = StreamingMode(false, false)
        abort()
        recoveryDelay = 0
    }

    private func abort() {
        mediaStream.setAudioTrack(nil)
        mediaStream.setVideoTrack(nil)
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

}
