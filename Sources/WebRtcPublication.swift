import WebRTC

// Thread-Safety: any public method can be called on any thread
class WebRtcPublication {
    
    private let publishURI: String
    private let unpublishURI: String
    private let context: ConferenceContext

    private var pc: RTCPeerConnection!
    private var recoveryDelay:Int = 0
    private var recoveryWorkItem: DispatchWorkItem!
    private var httpTask: URLSessionDataTask!

    private var mediaStream: MediaStream! // TODO: Should be volatile

    init(_ mediaURI: String, _ context: ConferenceContext) {
        self.publishURI = mediaURI + "/publish"
        self.unpublishURI = mediaURI + "/unpublish"
        self.context = context
    }

    func getMediaStream() -> MediaStream {
        return mediaStream
    }

    func open(_ mediaStream: MediaStream) {
        self.mediaStream = mediaStream
        context.execute {
            let recover: ((Error) -> Void) = { error in
                print("WebRTC publication to `\(self.publishURI)` will be recovered in \(self.recoveryDelay) seconds after a failure \(error)")
                if (self.pc != nil) {
                    self.pc.close() // TODO: There is no `dispose` and it seems that `close` doesn't dispose tracks?
//                    self.pc.dispose()
                    self.pc = nil
                }
                if (self.httpTask != nil) {
                    self.httpTask.cancel()
                    self.httpTask = nil
                }
                if (self.recoveryWorkItem != nil) {
                    self.recoveryWorkItem.cancel();
                    self.recoveryWorkItem = nil;
                }
                self.recoveryWorkItem = self.context.schedule({ self.open(mediaStream) }, self.recoveryDelay * 1000)
                self.recoveryDelay = min(self.recoveryDelay + 1, 10)
            }
            do {
                self.pc = MindSDK.createPeerConnection()
                self.pc.onIceGatheringStateChange = { iceGatheringState in
                    if (iceGatheringState == .complete) {
                        self.context.execute {
                            var data = [String: Any]();
                            data["type"] = "offer";
                            data["sdp"] = self.pc.localDescription!.description
                            data["candidates"] = [Any]();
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
                let constraints = RTCMediaConstraints(mandatoryConstraints: [ "OfferToReceiveAudio": "false", "OfferToReceiveVideo": "false" ], optionalConstraints: nil)
                if (mediaStream.getAudioTrack() != nil) {
                    self.pc.add(mediaStream.getAudioTrack(), streamIds: [])
                }
                if (mediaStream.getVideoTrack() != nil) {
                    self.pc.add(mediaStream.getVideoTrack(), streamIds: [])
                }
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
            } catch {
                recover(error)
            }
        }
    }

    func close(_ explicitly: Bool) {
        mediaStream = nil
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
            if (self.recoveryWorkItem != nil) {
                self.recoveryWorkItem.cancel()
                self.recoveryWorkItem = nil
            }
            if (explicitly) {
                self.httpTask = self.context.newHttpPost(self.unpublishURI, [:], {_,_,_ in })
            }
            self.recoveryDelay = 0
        }
    }

}
