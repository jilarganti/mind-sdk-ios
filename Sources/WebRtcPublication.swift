import WebRTC

// Thread-Safety: any public method can be called on any thread
class WebRtcPublication {

    // Thread-Safety: immutable references to thread-safe objects
    private let publishURI: String
    private let unpublishURI: String
    private let context: ConferenceContext

    // Thread-Safety: accessed only on the context thread
    private var pc: RTCPeerConnection!
    private var recoveryDelay:Int = 0
    private var recoveryWorkItem: DispatchWorkItem!
    private var httpTask: URLSessionDataTask!
    private var audioTransceiver: RTCRtpTransceiver!
    private var videoTransceiver: RTCRtpTransceiver!

    // Thread-Safety: accessed with a lock on `self`
    private var mediaStream: MediaStream!

    init(_ mediaURI: String, _ context: ConferenceContext) {
        self.publishURI = mediaURI + "/publish"
        self.unpublishURI = mediaURI + "/unpublish"
        self.context = context
    }

    func getMediaStream() -> MediaStream {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        return mediaStream
    }

    func open(_ mediaStream: MediaStream) {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        self.mediaStream = mediaStream
        context.execute {
            let recover: ((Error) -> Void) = { error in
                print("WebRTC publication to `\(self.publishURI)` will be recovered in \(self.recoveryDelay) seconds after a failure \(error)")
                self.abort()
                self.recoveryWorkItem = self.context.schedule({
                    objc_sync_enter(self)
                    defer { objc_sync_exit(self) }
                    self.open(self.mediaStream)
                }, self.recoveryDelay * 1000)
                self.recoveryDelay = min(self.recoveryDelay + 1, 10)
            }
            if (self.pc == nil) {
                var negotiationNeeded = true
                self.pc = MindSDK.createPeerConnection()
                self.pc.onIceGatheringStateChange = { iceGatheringState in
                    if (iceGatheringState == .complete && negotiationNeeded) {
                        self.context.execute {
                            negotiationNeeded = false
                            var data = [String: Any]()
                            data["type"] = "offer"
                            data["sdp"] = self.pc.localDescription!.description
                            data["candidates"] = [Any]()
                            self.httpTask = self.context.newHttpPost(self.publishURI, data, { data, response, error in
                                self.context.execute {
                                    do {
                                        if let error = error {
                                            throw error
                                        }
                                        guard let data = data else { return }
                                        guard let json = try JSONSerialization.jsonObject(with: data, options: []) as? [String: AnyObject] else { return }
                                        let description = RTCSessionDescription(type: .answer, sdp: json["sdp"] as! String)
                                        self.pc.setRemoteDescription(description, completionHandler: { error in
                                            self.context.execute {
                                                if let error = error {
                                                    recover(error)
                                                } else {
                                                    let candidates = json["candidates"] as! [[String:Any]]
                                                    for candidate in candidates {
                                                        self.pc.add(RTCIceCandidate(sdp: candidate["candidate"] as! String, sdpMLineIndex: candidate["sdpMLineIndex"] as! Int32, sdpMid: (candidate["sdpMid"] as! String)))
                                                    }
                                                }
                                            }
                                        })
                                    } catch {
                                        recover(error)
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
            self.audioTransceiver.sender.track = mediaStream.getAudioTrack()
            self.audioTransceiver.direction = mediaStream.getAudioTrack() != nil ? .sendOnly : .inactive
            self.videoTransceiver.sender.track = mediaStream.getVideoTrack()
            self.videoTransceiver.direction = mediaStream.getVideoTrack() != nil ? .sendOnly : .inactive
        }
    }

    func close(_ explicitly: Bool) {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        mediaStream = nil
        context.execute {
            self.abort()
            if (explicitly) {
                self.httpTask = self.context.newHttpPost(self.unpublishURI, [:], {_,_,_ in })
            }
            self.recoveryDelay = 0
        }
    }

    private func abort() {
        if (self.pc != nil) {
            self.pc.close() // TODO: There is no `dispose` and it seems that `close` doesn't dispose tracks?
//            self.pc.dispose()
            self.pc = nil
            self.audioTransceiver = nil
            self.videoTransceiver = nil
        }
        if (self.httpTask != nil) {
            self.httpTask.cancel()
            self.httpTask = nil
        }
        if (self.recoveryWorkItem != nil) {
            self.recoveryWorkItem.cancel()
            self.recoveryWorkItem = nil
        }
    }

}
