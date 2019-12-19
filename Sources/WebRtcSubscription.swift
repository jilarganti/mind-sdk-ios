import WebRTC

// Thread-Safety: any public method can be called on any thread
class WebRtcSubscription {

    // Thread-Safety: immutable references to thread-safe objects
    private let mediaStream: MediaStream
    private let subscribeURI: String
    private let context: ConferenceContext

    // Thread-Safety: accessed only on the context thread
    private var pc: RTCPeerConnection!
    private var recoveryDelay:Int = 0
    private var recoveryWorkItem: DispatchWorkItem!
    private var httpPost: URLSessionDataTask!
    private var audioTransceiver: RTCRtpTransceiver!
    private var videoTransceiver: RTCRtpTransceiver!

    // Thread-Safety: accessed with a lock on `self`
    private var mode: StreamingMode

    init(_ mediaURI: String, _ context: ConferenceContext) {
        self.subscribeURI = mediaURI + "/subscribe"
        self.context = context
        self.mode = StreamingMode(false, false)
        self.mediaStream = MediaStream()
        self.mediaStream.onclose = { self.close() }
    }

    func getMediaStream() -> MediaStream {
        return self.mediaStream
    }

    func getMode() -> StreamingMode {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        return mode
    }

    func open(_ mode: StreamingMode) {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        self.mode = mode
        context.execute {
            let recover: ((Error) -> Void) = { error in
                print("WebRTC subscription to `\(self.subscribeURI)` will be recovered in \(self.recoveryDelay) seconds after a failure \(error)")
                self.abort()
                self.recoveryWorkItem = self.context.schedule({ self.open(self.mode) }, self.recoveryDelay * 1000)
                self.recoveryDelay = min(self.recoveryDelay + 1, 10)
            }
            if (self.pc == nil) {
                var negotiationNeeded = true
                self.pc = MindSDK.createPeerConnection()
                self.pc.onIceGatheringStateChange = { iceGatheringState in
                    if (iceGatheringState == .complete && negotiationNeeded) {
                        self.context.execute {
                            negotiationNeeded = false
                            var data = [String: String]()
                            data["type"] = "offer"
                            data["sdp"] = self.pc.localDescription!.description
                            self.httpPost = self.context.newHttpPost(self.subscribeURI, data, { data, response, error in
                                self.context.execute {
                                    if let error = error {
                                        if ((error as NSError).code != NSURLErrorCancelled) {
                                            recover(error)
                                        }
                                    } else {
                                        do {
                                            guard let data = data else { return }
                                            guard let dto = try JSONSerialization.jsonObject(with: data, options: []) as? [String: AnyObject] else { return }
                                            let description = RTCSessionDescription(type: .answer, sdp: dto["sdp"] as! String)
                                            self.pc.setRemoteDescription(description, completionHandler: { error in
                                                self.context.execute {
                                                    if let error = error {
                                                        recover(error)
                                                    }
                                                }
                                            })
                                        } catch {
                                            recover(error)
                                        }
                                    }
                                }
                            })
                        }
                    }
                }
                self.pc.onConnectionStateChange = { connectionState in
                    self.context.execute {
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
                self.pc.onRenegotiationNeeded = {
                    self.context.execute {
                        negotiationNeeded = true
                        self.pc.offer(for: RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil), completionHandler: { description, error in
                            self.context.execute {
                                if let error = error {
                                    recover(error)
                                } else {
                                    self.pc.setLocalDescription(description!, completionHandler: { error in
                                        if let error = error {
                                            recover(error)
                                        } else {
                                            if (self.pc.iceGatheringState == .complete) {
                                                self.pc.onIceGatheringStateChange(.complete)
                                            }
                                        }
                                    })
                                }
                            }
                        })
                    }
                }
                let inactive = RTCRtpTransceiverInit()
                inactive.direction = .inactive
                self.audioTransceiver = self.pc.addTransceiver(of: .audio, init: inactive)
                self.videoTransceiver = self.pc.addTransceiver(of: .video, init: inactive)
            }
            if (mode.isAudio()) {
                self.audioTransceiver.direction = .recvOnly
                self.audioTransceiver.receiver.track!.isEnabled = false
                self.mediaStream.setAudioTrack(self.audioTransceiver.receiver.track as! RTCAudioTrack)
            } else {
                self.audioTransceiver.direction = .inactive
                self.mediaStream.setAudioTrack(nil)
            }
            if (mode.isVideo()) {
                self.videoTransceiver.direction = .recvOnly
                self.mediaStream.setVideoTrack(self.videoTransceiver.receiver.track as! RTCVideoTrack)
            } else {
                self.videoTransceiver.direction = .inactive
                self.mediaStream.setVideoTrack(nil)
            }
        }
    }

    func close() {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        mode = StreamingMode(false, false)
        context.execute {
            self.abort()
            self.recoveryDelay = 0
        }
    }

    private func abort() {
        self.mediaStream.setAudioTrack(nil)
        self.mediaStream.setVideoTrack(nil)
        if (self.pc != nil) {
            self.pc.close() // TODO: There is no `dispose` and it seems that `close` doesn't dispose tracks?
//            self.pc.dispose()
            self.pc = nil
            self.audioTransceiver = nil
            self.videoTransceiver = nil
        }
        if (self.httpPost != nil) {
            self.httpPost.cancel()
            self.httpPost = nil
        }
        if (self.recoveryWorkItem != nil) {
            self.recoveryWorkItem.cancel()
            self.recoveryWorkItem = nil
        }
    }

}
