import Promises
import WebRTC

// Thread-Safety: any public method can be called on the main thread only
class WebRtcSubscription: MediaStreamAudioSupplier, MediaStreamVideoSupplier {

    // Thread-Safety: all methods of `session` except `executeOnMainThread` are accessed on the main thread only
    private let session: ConferenceSession

    // Thread-Safety: accessed on the main thread only
    private let subscribeURI: String
    private var audioEnabled: Bool
    private var videoEnabled: Bool
    private var audioConsumer: MediaStream!
    private var videoConsumer: MediaStream!
    private var pc: RTCPeerConnection! // Thread-Safety: accessed on the background treadh and on the main thread
    private var negotiating: Bool
    private var recoveryWorkItem: DispatchWorkItem!
    private var recoveryDelay:Int = 0
    private var recoveryStartTimestamp: Int64!
    private var httpPost: URLSessionDataTask!
    private var audioTransceiver: RTCRtpTransceiver!
    private var videoTransceiver: RTCRtpTransceiver!
    private var destroyed: Bool = false

    private var maxVideoBitrate: Int32

    private var statisticsUpdatingWorkItem: DispatchWorkItem!
    private var oldStatistics: [String: Int64]!
    private var audioTotalDuration: Int64
    private var audioTotalRecoveryDuration: Int64
    private var audioTotalSilenceDuration: Int64
    private var videoTotalDuration: Int64
    private var videoTotalRecoveryDuration: Int64
    private var videoTotalFreezesDuration: Int64
    private var transports: [String]

    init(_ session: ConferenceSession, _ mediaURI: String, _ audioEnabled: Bool, _ videoEnabled: Bool) {
        self.session = session
        self.subscribeURI = mediaURI + "/subscribe"
        self.audioEnabled = audioEnabled
        self.videoEnabled = videoEnabled
        self.negotiating = false
        self.maxVideoBitrate = Int32.max
        self.audioTotalDuration = 0
        self.audioTotalRecoveryDuration = 0
        self.audioTotalSilenceDuration = 0
        self.videoTotalDuration = 0
        self.videoTotalRecoveryDuration = 0
        self.videoTotalFreezesDuration = 0
        self.transports = []
    }

    func isReceivingAudio() -> Bool {
        return audioTransceiver != nil && audioTransceiver.direction == .recvOnly
    }

    func isReceivingVideo() -> Bool {
        return videoTransceiver != nil && videoTransceiver.direction == .recvOnly
    }

    func isAudioEnabled() -> Bool {
        return audioEnabled
    }

    func setAudioEnabled(_ audioEnabled: Bool) {
        if (self.audioEnabled != audioEnabled) {
            self.audioEnabled = audioEnabled
            if (audioConsumer != nil && audioEnabled || videoConsumer != nil && videoEnabled) {
                acquire()
            } else {
                release()
            }
        }
    }

    func isVideoEnabled() -> Bool {
        return videoEnabled
    }

    func setVideoEnabled(_ videoEnabled: Bool) {
        if (self.videoEnabled != videoEnabled) {
            self.videoEnabled = videoEnabled
            if (audioConsumer != nil && audioEnabled || videoConsumer != nil && videoEnabled) {
                acquire()
            } else {
                release()
            }
        }
    }

    func destroy() {
        destroyed = true
        release()
        audioConsumer = nil
        videoConsumer = nil
        maxVideoBitrate = Int32.max
        audioTotalDuration = 0
        audioTotalRecoveryDuration = 0
        audioTotalSilenceDuration = 0
        videoTotalDuration = 0
        videoTotalRecoveryDuration = 0
        videoTotalFreezesDuration = 0
        transports.removeAll()
    }

    func addAudioConsumer(_ consumer: MediaStream) {
        if (!destroyed) {
            audioConsumer = consumer
            if (isReceivingAudio()) {
                consumer.onAudioBuffer(MediaStreamAudioBuffer(audioTransceiver.receiver.track as! RTCAudioTrack, true))
            } else {
                if (audioEnabled) {
                    acquire()
                } else {
                    consumer.onAudioBuffer(nil)
                }
            }
        }
    }

    func removeAudioConsumer(_ consumer: MediaStream) {
        if (!destroyed) {
            if (audioConsumer == consumer) {
                audioConsumer = nil
                consumer.onAudioBuffer(nil)
                if (audioEnabled) {
                    if (videoEnabled && videoConsumer != nil) {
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
            videoConsumer = consumer
            if (isReceivingVideo()) {
                if (maxVideoBitrate != consumer.getMaxVideoBitrate()) {
                    pc.onRenegotiationNeeded()
                }
                consumer.onVideoBuffer(MediaStreamVideoBuffer(videoTransceiver.receiver.track as! RTCVideoTrack, true, Int.max, 1, 1.0))
            } else {
                if (videoEnabled) {
                    acquire()
                } else {
                    consumer.onVideoBuffer(nil)
                }
            }
        }
    }

    func removeVideoConsumer(_ consumer: MediaStream) {
        if (!destroyed) {
            if (videoConsumer == consumer) {
                videoConsumer = nil
                consumer.onVideoBuffer(nil)
                if (videoEnabled) {
                    if (audioEnabled && audioConsumer != nil) {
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
            if (self.recoveryStartTimestamp == nil) {
                self.recoveryStartTimestamp = Int64(Date().timeIntervalSince1970 * 1000)
            }
            self.recoveryWorkItem = self.session.scheduleOnMainThread({ self.acquire() }, self.recoveryDelay * 1000)
            self.recoveryDelay = min(self.recoveryDelay + 1, 10)
        }
        if (pc == nil) {
            pc = MindSDK.createPeerConnection()
            let PC = pc
            pc.onConnectionStateChange = { connectionState in
                self.session.executeOnMainThread {
                    if (self.pc === PC) {
                        switch (connectionState) {
                            case .connected:
                                self.recoveryDelay = 0
                                if (self.recoveryStartTimestamp != nil) {
                                    let dT = Int64(Date().timeIntervalSince1970 * 1000) - max(self.recoveryStartTimestamp, self.oldStatistics["timestamp"]!)
                                    if (self.isReceivingAudio()) {
                                        self.audioTotalRecoveryDuration += dT
                                    }
                                    if (self.isReceivingVideo()) {
                                        self.videoTotalRecoveryDuration += dT
                                    }
                                    self.recoveryStartTimestamp = nil
                                }
                            case .failed:
                                recover(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Connection failed"]))
                            default:
                                break
                        }
                    }
                }
            }
            pc.onRenegotiationNeeded = {
                self.session.executeOnMainThread {
                    if (self.pc === PC) {
                        if (!self.negotiating) {
                            self.negotiating = true
                            self.pc.offer(for: RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil), completionHandler: { description, error in
                                DispatchQueue.global(qos: .background).async {
                                    if (self.pc === PC) {
                                        if let error = error {
                                            self.session.executeOnMainThread {
                                                recover(error)
                                            }
                                        } else {
                                            self.pc.setLocalDescription(description!, completionHandler: { error in
                                                self.session.executeOnMainThread {
                                                    if (self.pc === PC) {
                                                        if let error = error {
                                                            recover(error)
                                                        } else {
                                                            let localSdp = self.pc.localDescription!.sdp
                                                            let requestDTO = [ "sdp": self.fixLocalSdp(localSdp) ]
                                                            self.session.newHttpPost(self.subscribeURI, requestDTO, { httpPost in self.httpPost = httpPost }).then({ responseDTO in
                                                                DispatchQueue.global(qos: .background).async {
                                                                    if (self.pc === PC) {
                                                                        let description = RTCSessionDescription(type: .answer, sdp: self.fixRemoteSdp(responseDTO["sdp"] as! String, localSdp))
                                                                        self.pc.setRemoteDescription(description, completionHandler: { error in
                                                                            self.session.executeOnMainThread {
                                                                                if (self.pc === PC) {
                                                                                    if let error = error {
                                                                                        recover(error)
                                                                                    } else {
                                                                                        self.negotiating = false
                                                                                        if (self.maxVideoBitrate != (self.videoConsumer != nil ? self.videoConsumer.getMaxVideoBitrate() : Int32.max)) {
                                                                                            self.pc.onRenegotiationNeeded()
                                                                                        }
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
                                            })
                                        }
                                    }
                                }
                            })
                        }
                    }
                }
            }
            let inactive = RTCRtpTransceiverInit()
            inactive.direction = .inactive
            audioTransceiver = pc.addTransceiver(of: .audio, init: inactive)
            videoTransceiver = pc.addTransceiver(of: .video, init: inactive)
            if (statisticsUpdatingWorkItem == nil) {
                oldStatistics = nil
                updateStatistics()
                statisticsUpdatingWorkItem = session.scheduleOnMainThreadWithFixedDelay({ self.updateStatistics() }, 1000)
            }
        }
        if (audioConsumer != nil && audioEnabled) {
            audioTransceiver.direction = .recvOnly
            fireAudioBuffer(MediaStreamAudioBuffer(audioTransceiver.receiver.track as! RTCAudioTrack, true))
        } else {
            audioTransceiver.direction = .inactive
            fireAudioBuffer(nil)
        }
        if (videoConsumer != nil && videoEnabled) {
            videoTransceiver.direction = .recvOnly
            fireVideoBuffer(MediaStreamVideoBuffer(videoTransceiver.receiver.track as! RTCVideoTrack, true, Int.max, 1, 1.0))
        } else {
            videoTransceiver.direction = .inactive
            fireVideoBuffer(nil)
        }
    }

    private func release() {
        abort()
        if (statisticsUpdatingWorkItem != nil) {
            statisticsUpdatingWorkItem.cancel()
            statisticsUpdatingWorkItem = nil
        }
        recoveryDelay = 0
        recoveryStartTimestamp = nil
    }
    
    private func fireAudioBuffer(_ audioBuffer: MediaStreamAudioBuffer!) {
        if (audioConsumer != nil) {
            audioConsumer.onAudioBuffer(audioBuffer)
        }
    }
    
    private func fireVideoBuffer(_ videoBuffer: MediaStreamVideoBuffer!) {
        if (videoConsumer != nil) {
            videoConsumer.onVideoBuffer(videoBuffer)
        }
    }

    private func abort() {
        fireAudioBuffer(nil)
        fireVideoBuffer(nil)
        negotiating = false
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
        if (oldStatistics != nil) {
            oldStatistics = nil
            updateStatistics()
        }
    }

    private func updateStatistics() {
        var newStatistics: [String: Int64] = [:]
        newStatistics["roundTripTime"] = 0
        newStatistics["audioBytesReceived"] = 0
        newStatistics["audioJitterBufferDelay"] = 0
        newStatistics["audioJitterBufferEmittedCount"] = 0
        newStatistics["audioPacketsReceived"] = 0
        newStatistics["audioPacketsLost"] = 0
        newStatistics["audioLevel"] = 0
        newStatistics["audioSamplesPlayedOut"] = 0
        newStatistics["audioSilenceDuration"] = 0
        newStatistics["videoBytesReceived"] = 0
        newStatistics["videoJitterBufferDelay"] = 0
        newStatistics["videoJitterBufferEmittedCount"] = 0
        newStatistics["videoPacketsReceived"] = 0
        newStatistics["videoPacketsLost"] = 0
        newStatistics["videoWidth"] = 0
        newStatistics["videoHeight"] = 0
        newStatistics["videoFramesPlayedOut"] = 0
        if (oldStatistics == nil) {
            let currentTimestamp = Int64(Date().timeIntervalSince1970 * 1000)
            newStatistics["timestamp"] = currentTimestamp
            oldStatistics = newStatistics
        } else {
            let PC = pc
            let gettingStatsPromise = Promise<RTCStatisticsReport?>.pending()
            if (pc == nil) {
                gettingStatsPromise.fulfill(nil)
            } else {
                pc.statistics { report in
                    gettingStatsPromise.fulfill(report)
                }
            }
            gettingStatsPromise.then({ report in
                if (self.pc == PC) {
                    let currentTimestamp = Int64(Date().timeIntervalSince1970 * 1000)
                    newStatistics["timestamp"] = currentTimestamp
                    if (report != nil) {
                        var selectedCandidatePair: RTCStatistics! = nil
                        var localCandidate: RTCStatistics! = nil
                        var remoteCandidate: RTCStatistics! = nil
                        var audioInboundRtp: RTCStatistics! = nil
                        var videoInboundRtp: RTCStatistics! = nil
                        var audioTrack: RTCStatistics! = nil
                        var videoTrack: RTCStatistics! = nil
                        for stats in report!.statistics.values {
                            switch ("\(stats.values["kind"] as? String ?? "nil")-\(stats.type)") {
                                case "nil-transport":
                                    if (stats.values["selectedCandidatePairId"] != nil) {
                                        selectedCandidatePair = report!.statistics[stats.values["selectedCandidatePairId"] as! String]
                                        if (selectedCandidatePair != nil) {
                                            localCandidate = report!.statistics[selectedCandidatePair.values["localCandidateId"] as! String]
                                            remoteCandidate = report!.statistics[selectedCandidatePair.values["remoteCandidateId"] as! String]
                                        }
                                    }
                                case "audio-inbound-rtp":
                                    audioInboundRtp = stats
                                case "video-inbound-rtp":
                                    videoInboundRtp = stats
                                case "audio-track":
                                    audioTrack = stats
                                case "video-track":
                                    videoTrack = stats
                                default:
                                    break
                            }
                        }
                        if (selectedCandidatePair != nil && localCandidate != nil && remoteCandidate != nil) {
                            let transport = "\(localCandidate.values["protocol"]!) \(localCandidate.values["ip"]!) \(localCandidate.values["port"]!) \(remoteCandidate.values["ip"]!) \(remoteCandidate.values["port"]!)"
                            if (self.transports.count == 0 || self.transports.first != transport) {
                                self.transports.insert(transport, at: 0)
                                if (self.transports.count > 5) {
                                    self.transports.removeLast()
                                }
                            }
                            newStatistics["roundTripTime"] = Int64(selectedCandidatePair.values["currentRoundTripTime"] as! Double * 1000)
                        }
                        if (audioInboundRtp != nil) {
                            newStatistics["audioBytesReceived"] = (audioInboundRtp.values["bytesReceived"] as! Int64)
                            newStatistics["audioPacketsReceived"] = (audioInboundRtp.values["packetsReceived"] as! Int64)
                            newStatistics["audioPacketsLost"] = (audioInboundRtp.values["packetsLost"] as! Int64)
                        }
                        if (audioTrack != nil) {
                            newStatistics["audioJitterBufferDelay"] = Int64(audioTrack.values["jitterBufferDelay"] as! Double * 1000)
                            newStatistics["audioJitterBufferEmittedCount"] = (audioTrack.values["jitterBufferEmittedCount"] as! Int64)
                            newStatistics["audioLevel"] = Int64((audioTrack.values["audioLevel"] as? Double ?? 0) * 100.0) // FIXME: There could be no `audioLevel` in the firsts reports, so we use `?? 0`
                            newStatistics["audioSamplesPlayedOut"] = (audioTrack.values["totalSamplesReceived"] as! Int64) - (audioTrack.values["concealedSamples"] as! Int64)
                            newStatistics["audioSilenceDuration"] = audioTrack.values["silentConcealedSamples"] as! Int64 / 48
                        }
                        if (videoInboundRtp != nil) {
                            newStatistics["videoBytesReceived"] = (videoInboundRtp.values["bytesReceived"] as! Int64)
                            newStatistics["videoPacketsReceived"] = (videoInboundRtp.values["packetsReceived"] as! Int64)
                            newStatistics["videoPacketsLost"] = (videoInboundRtp.values["packetsLost"] as! Int64)
                        }
                        if (videoTrack != nil) {
                            newStatistics["videoJitterBufferDelay"] = Int64(videoTrack.values["jitterBufferDelay"] as! Double * 1000)
                            newStatistics["videoJitterBufferEmittedCount"] = (videoTrack.values["jitterBufferEmittedCount"] as! Int64)
                            if (videoTrack.values["frameWidth"] != nil) {
                                newStatistics["videoWidth"] = (videoTrack.values["frameWidth"] as! Int64)
                            }
                            if (videoTrack.values["frameHeight"] != nil) {
                                newStatistics["videoHeight"] = (videoTrack.values["frameHeight"] as! Int64)
                            }
                            newStatistics["videoFramesPlayedOut"] = (videoTrack.values["framesReceived"] as! Int64) - (videoTrack.values["framesDropped"] as! Int64)
                        }
                    }
                    let dT = Double(newStatistics["timestamp"]! - self.oldStatistics["timestamp"]!) / 1000.0
                    var audioStatistics = MediaStreamAudioStatistics(0, 0, 0, 0, 0, 0, self.audioTotalDuration, self.audioTotalRecoveryDuration, self.audioTotalSilenceDuration, self.transports)
                    var videoStatistics = MediaStreamVideoStatistics(0, 0, 0, 0, 0, 0, 0, self.videoTotalDuration, self.videoTotalRecoveryDuration, self.videoTotalFreezesDuration, self.transports)
                    if (self.isReceivingAudio()) {
                        self.audioTotalDuration += currentTimestamp - self.oldStatistics["timestamp"]!
                        if (self.recoveryStartTimestamp != nil) {
                            self.audioTotalRecoveryDuration += currentTimestamp - max(self.recoveryStartTimestamp, self.oldStatistics["timestamp"]!)
                        }
                        let audioSilenceDuration = newStatistics["audioSilenceDuration"]! - self.oldStatistics["audioSilenceDuration"]!
                        if (audioSilenceDuration > 100) {
                            self.audioTotalSilenceDuration += audioSilenceDuration
                        }
                        audioStatistics = MediaStreamAudioStatistics(Int32(newStatistics["roundTripTime"]!),
                                                                     Double(newStatistics["audioBytesReceived"]! - self.oldStatistics["audioBytesReceived"]!) * 8.0 / dT,
                                                                     Double(newStatistics["audioJitterBufferDelay"]! - self.oldStatistics["audioJitterBufferDelay"]!) * 1.0 / Double(newStatistics["audioJitterBufferEmittedCount"]! - self.oldStatistics["audioJitterBufferEmittedCount"]!),
                                                                     Double(newStatistics["audioPacketsLost"]! - self.oldStatistics["audioPacketsLost"]!) * 100.0 / Double(newStatistics["audioPacketsReceived"]! - self.oldStatistics["audioPacketsReceived"]! + newStatistics["audioPacketsLost"]! - self.oldStatistics["audioPacketsLost"]!),
                                                                     Int32(newStatistics["audioLevel"]!),
                                                                     Double(newStatistics["audioSamplesPlayedOut"]! - self.oldStatistics["audioSamplesPlayedOut"]!) / dT,
                                                                     self.audioTotalDuration,
                                                                     self.audioTotalRecoveryDuration,
                                                                     self.audioTotalSilenceDuration,
                                                                     self.transports)
                    }
                    if (self.isReceivingVideo()) {
                        self.videoTotalDuration += currentTimestamp - self.oldStatistics["timestamp"]!
                        if (self.recoveryStartTimestamp != nil) {
                            self.videoTotalRecoveryDuration += currentTimestamp - max(self.recoveryStartTimestamp, self.oldStatistics["timestamp"]!)
                        }
                        let videoRate = Double(newStatistics["videoFramesPlayedOut"]! - self.oldStatistics["videoFramesPlayedOut"]!) / dT
                        if (videoRate < 1) {
                            self.videoTotalFreezesDuration += currentTimestamp - self.oldStatistics["timestamp"]!
                        }
                        videoStatistics = MediaStreamVideoStatistics(Int32(newStatistics["roundTripTime"]!),
                                                                     Double(newStatistics["videoBytesReceived"]! - self.oldStatistics["videoBytesReceived"]!) * 8.0 / dT,
                                                                     Double(newStatistics["videoJitterBufferDelay"]! - self.oldStatistics["videoJitterBufferDelay"]!) * 1.0 / Double(newStatistics["videoJitterBufferEmittedCount"]! - self.oldStatistics["videoJitterBufferEmittedCount"]!),
                                                                     Double(newStatistics["videoPacketsLost"]! - self.oldStatistics["videoPacketsLost"]!) * 100.0 / Double(newStatistics["videoPacketsReceived"]! - self.oldStatistics["videoPacketsReceived"]! + newStatistics["videoPacketsLost"]! - self.oldStatistics["videoPacketsLost"]!),
                                                                     Int32(newStatistics["videoWidth"]!),
                                                                     Int32(newStatistics["videoHeight"]!),
                                                                     videoRate,
                                                                     self.videoTotalDuration,
                                                                     self.videoTotalRecoveryDuration,
                                                                     self.videoTotalFreezesDuration,
                                                                     self.transports)
                    }
                    if (self.audioConsumer != nil) {
                        self.audioConsumer.onAudioStatistics(self, audioStatistics)
                    }
                    if (self.videoConsumer != nil) {
                        self.videoConsumer.onVideoStatistics(self, videoStatistics)
                    }
                    self.oldStatistics = newStatistics
                }
            })
        }
    }

    private func fixLocalSdp(_ localSdp: String) -> String {
        var localSdpSections = localSdp.replacingOccurrences(of: "\r\na=candidate:.*", with: "", options: .regularExpression)
                                       .replacingOccurrences(of: "\r\nm=", with: "\r\n\0m=").components(separatedBy: "\0")
        for i in  0..<localSdpSections.count {
            if (localSdpSections[i].starts(with: "m=video")) {
                // FIXME: Since WebRTC provides no API for choosing maximum bitrate of the receiving video, we have to
                // munge the offer SDP and add `b=TIAS` attribute for video section manually to set the maximum bitrate
                // of the video which we are going to receive.
                maxVideoBitrate = (videoConsumer != nil ? videoConsumer.getMaxVideoBitrate() : Int32.max)
                if (maxVideoBitrate < Int32.max) {
                    localSdpSections[i] = localSdpSections[i] + "b=TIAS:\(maxVideoBitrate)\r\n"
                }
            }
        }
        return localSdpSections.joined()
    }

    private func fixRemoteSdp(_ remoteSdp: String, _ localSdp: String) -> String {
        return remoteSdp
    }

}
