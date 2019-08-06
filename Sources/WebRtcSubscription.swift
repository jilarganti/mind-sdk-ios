import WebRTC

// Thread-Safety: any public method can be called on any thread
class WebRtcSubscription {

    // Thread-Safety: immutable references to thread-safe objects
    private let mediaStream: MediaStream
    private let subscribeURI: String
    private let context: ConferenceContext

    // Thread-Safety: accessed only on the context thread
    private var pc: RTCPeerConnection!
    private var recoveryDelay:Int = 0;
    private var recoveryWorkItem: DispatchWorkItem!
    private var httpTask: URLSessionDataTask!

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

    func open(_ mode: StreamingMode, _ data: [String: Any]) {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        self.mode = mode
        context.execute {
            let recover: ((Error) -> Void) = { error in
                print("WebRTC subscription to `\(self.subscribeURI)` will be recovered in \(self.recoveryDelay) seconds after a failure \(error)")
                if (self.pc != nil) {
                    self.pc.close() // TODO: There is no `dispose` and it seems that `close` doesn't dispose tracks?
//                    self.pc.dispose()
                    self.pc = nil
                }
                self.mediaStream.setAudioTrack(nil) // It seems that `pc.dispose()` is also disposing all the
                self.mediaStream.setVideoTrack(nil) // tracks, so there is no need to dispose them explicitly.
                if (self.httpTask != nil) {
                    self.httpTask.cancel()
                    self.httpTask = nil
                }
                if (self.recoveryWorkItem != nil) {
                    self.recoveryWorkItem.cancel();
                    self.recoveryWorkItem = nil;
                }
                self.recoveryWorkItem = self.context.schedule({ self.open(mode, data) }, self.recoveryDelay * 1000)
                self.recoveryDelay = min(self.recoveryDelay + 1, 10)
            }
            self.pc = MindSDK.createPeerConnection()
            self.pc.onIceGatheringStateChange = { iceGatheringState in
                if (iceGatheringState == .complete) {
                    self.context.execute {
                        var data = data;
                        data["type"] = "offer";
                        data["sdp"] = self.pc.localDescription!.description
                        data["candidates"] = [Any]();
                        self.httpTask = self.context.newHttpPost(self.subscribeURI, data, { data, response, error in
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
            self.pc.onIceConnectionStateChange = { iceConnectionState in
                self.context.execute {
                    switch (iceConnectionState) {
                        case .connected:
                            self.recoveryDelay = 0;
                        case .failed:
                            recover(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Ice connection failed"]));
                        default:
                            break;
                    }
                }
            }
            self.pc.onTrack = { rtpReceiver, mediaStreams in
                if (rtpReceiver.track is RTCAudioTrack) {
                    rtpReceiver.track?.isEnabled = false
                }
                self.context.execute {
                    if (rtpReceiver.track is RTCAudioTrack) {
                        self.mediaStream.setAudioTrack(rtpReceiver.track as? RTCAudioTrack);
                    }
                    if (rtpReceiver.track is RTCVideoTrack) {
                        self.mediaStream.setVideoTrack(rtpReceiver.track as? RTCVideoTrack);
                    }
                }
            }
            let constraints = RTCMediaConstraints(mandatoryConstraints: [ "OfferToReceiveAudio": String(mode.isAudio()), "OfferToReceiveVideo": String(mode.isVideo())], optionalConstraints: nil)
            self.pc.offer(for: constraints, completionHandler: { description, error in
                self.context.execute {
                    if let error = error {
                        recover(error)
                    } else {
                        self.pc.setLocalDescription(description!, completionHandler: { error in
                            if let error = error {
                                recover(error)
                            }
                        })
                    }
                }
            })
        }
    }

    func close() {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        mode = StreamingMode(false, false);
        context.execute {
            if (self.pc != nil) {
                self.pc.close() // TODO: There is no `dispose` and it seems that `close` doesn't dispose tracks?
//                self.pc.dispose();
                self.pc = nil;
            }
            if (self.httpTask != nil) {
                self.httpTask.cancel();
                self.httpTask = nil;
            }
            self.mediaStream.setAudioTrack(nil) // It seems that `pc.dispose()` is also disposing all the
            self.mediaStream.setVideoTrack(nil) // tracks, so there is no need to dispose them explicitly.
            if (self.recoveryWorkItem != nil) {
                self.recoveryWorkItem.cancel()
                self.recoveryWorkItem = nil
            }
            self.recoveryDelay = 0
        }
    }

    func getMode() -> StreamingMode {
        objc_sync_enter(self)
        defer { objc_sync_exit(self) }
        return mode;
    }

}
