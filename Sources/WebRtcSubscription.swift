import WebRTC

// Thread-Safety: any public method can be called on the main thread only
class WebRtcSubscription: MediaStreamAudioSupplier, MediaStreamVideoSupplier {

    private var audioConsumers = Set<MediaStream>()
    private var videoConsumers = Set<MediaStream>()

    // Thread-Safety: immutable references to thread-safe objects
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
    private var audioTrack: RTCAudioTrack!
    private var videoTrack: RTCVideoTrack!
    private var destroyed: Bool = false

    init(_ context: ConferenceContext, _ mediaURI: String) {
        self.subscribeURI = mediaURI + "/subscribe"
        self.context = context
    }

    func destroy() {
        destroyed = true
        release()
        audioConsumers.removeAll()
        videoConsumers.removeAll()
    }

    func addAudioConsumer(_ consumer: MediaStream) {
        if (!destroyed) {
            if (audioConsumers.insert(consumer).inserted) {
                if (audioConsumers.count == 1) {
                    acquire()
                } else {
                    consumer.setAudioTrack(audioTrack)
                }
            }
        }
    }

    func removeAudioConsumer(_ consumer: MediaStream) {
        if (!destroyed) {
            if (audioConsumers.remove(consumer) != nil) {
                consumer.setAudioTrack(nil)
                if (audioConsumers.count == 0) {
                    if (videoConsumers.count == 0) {
                        release()
                    } else {
                        acquire()
                    }
                }
            }
        }
    }

    func addVideoConsumer(_ consumer: MediaStream) {
        if (!destroyed) {
            if (videoConsumers.insert(consumer).inserted) {
                if (videoConsumers.count == 1) {
                    acquire()
                } else {
                    consumer.setVideoTrack(videoTrack)
                }
            }
        }
    }

    func removeVideoConsumer(_ consumer: MediaStream) {
        if (!destroyed) {
            if (videoConsumers.remove(consumer) != nil) {
                consumer.setVideoTrack(nil)
                if (videoConsumers.count == 0) {
                    if (audioConsumers.count == 0) {
                        release()
                    } else {
                        acquire()
                    }
                }
            }
        }
    }

    private func acquire() {
        let recover: ((Error) -> Void) = { error in
            print("WebRTC subscription to `\(self.subscribeURI)` will be recovered in \(self.recoveryDelay) seconds after a failure \(error)")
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
        if (audioConsumers.count > 0) {
            audioTransceiver.direction = .recvOnly
            audioTrack = audioTransceiver.receiver.track as? RTCAudioTrack
        } else {
            audioTransceiver.direction = .inactive
            audioTrack = nil
        }
        if (videoConsumers.count > 0) {
            videoTransceiver.direction = .recvOnly
            videoTrack = videoTransceiver.receiver.track as? RTCVideoTrack
        } else {
            videoTransceiver.direction = .inactive
            videoTrack = nil
        }
        fireAudioTrack(audioTrack)
        fireVideoTrack(videoTrack)
    }

    private func release() {
        abort()
        recoveryDelay = 0
    }
    
    private func fireAudioTrack(_ audioTrack: RTCAudioTrack!) {
        for consumer in audioConsumers {
            consumer.setAudioTrack(audioTrack)
        }
    }
    
    private func  fireVideoTrack(_ videoTrack: RTCVideoTrack!) {
        for consumer in videoConsumers {
            consumer.setVideoTrack(videoTrack)
        }
    }

    private func abort() {
        fireAudioTrack(nil)
        fireVideoTrack(nil)
        if (pc != nil) {
            let pc = self.pc!
            // We close PeerConnection on the background thread (i.e. out of the main thread) because it the closing could take significant amount of time (several hundreds ms).
            DispatchQueue.global(qos: .background).async { pc.close() }
            self.pc = nil
            audioTransceiver = nil
            videoTransceiver = nil
            audioTrack = nil
            videoTrack = nil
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
