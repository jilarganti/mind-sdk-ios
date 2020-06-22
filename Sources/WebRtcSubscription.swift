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
    private var receiveAudio: Bool
    private var receiveVideo: Bool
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
        self.receiveAudio = true
        self.receiveVideo = true
    }

    func setConstraints(_ receiveAudio: Bool, _ receiveVideo: Bool) {
        if (self.receiveAudio != receiveAudio || self.receiveVideo != receiveVideo) {
            self.receiveAudio = receiveAudio;
            self.receiveVideo = receiveVideo;
            if (audioConsumers.count > 0 && receiveAudio || videoConsumers.count > 0 && receiveVideo) {
                acquire();
            } else {
                release();
            }
        }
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
                if (audioConsumers.count == 1 && receiveAudio) {
                    acquire()
                } else {
                    consumer.onAudioTrack(audioTrack)
                }
            }
        }
    }

    func removeAudioConsumer(_ consumer: MediaStream) {
        if (!destroyed) {
            if (audioConsumers.remove(consumer) != nil) {
                consumer.onAudioTrack(nil)
                if (audioConsumers.count == 0 && receiveAudio) {
                    if (videoConsumers.count > 0 && receiveVideo) {
                        acquire()
                    } else {
                        release()
                    }
                }
            }
        }
    }

    func addVideoConsumer(_ consumer: MediaStream) {
        if (!destroyed) {
            if (videoConsumers.insert(consumer).inserted) {
                if (videoConsumers.count == 1 && receiveVideo) {
                    acquire()
                } else {
                    consumer.onVideoTrack(videoTrack)
                }
            }
        }
    }

    func removeVideoConsumer(_ consumer: MediaStream) {
        if (!destroyed) {
            if (videoConsumers.remove(consumer) != nil) {
                consumer.onVideoTrack(nil)
                if (videoConsumers.count == 0 && receiveVideo) {
                    if (audioConsumers.count > 0 && receiveAudio) {
                        acquire()
                    } else {
                        release()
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
        if (audioConsumers.count > 0 && receiveAudio) {
            audioTransceiver.direction = .recvOnly
            fireAudioTrack(audioTransceiver.receiver.track as? RTCAudioTrack)
        } else {
            audioTransceiver.direction = .inactive
            fireAudioTrack(nil)
        }
        if (videoConsumers.count > 0 && receiveVideo) {
            videoTransceiver.direction = .recvOnly
            fireVideoTrack(videoTransceiver.receiver.track as? RTCVideoTrack)
        } else {
            videoTransceiver.direction = .inactive
            fireVideoTrack(nil)
        }
    }

    private func release() {
        abort()
        recoveryDelay = 0
    }
    
    private func fireAudioTrack(_ audioTrack: RTCAudioTrack!) {
        if (self.audioTrack != audioTrack) {
            self.audioTrack = audioTrack
            for consumer in audioConsumers {
                consumer.onAudioTrack(audioTrack)
            }
        }
    }
    
    private func  fireVideoTrack(_ videoTrack: RTCVideoTrack!) {
        if (self.videoTrack != videoTrack) {
            self.videoTrack = videoTrack
            for consumer in videoConsumers {
                consumer.onVideoTrack(videoTrack)
            }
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
