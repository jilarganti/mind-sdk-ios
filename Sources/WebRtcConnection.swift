import Promises
import WebRTC

// Thread-Safety: any public method can be called on the main thread only
class WebRtcConnection: MediaStreamAudioConsumer, MediaStreamVideoConsumer, Hashable {

    // Thread-Safety: all methods of `session` except `executeOnMainThread` are accessed on the main thread only
    private let session: ConferenceSession

    // Thread-Safety: accessed on the main thread only
    private let publishURI: String
    private let unpublishURI: String
    private var pc: RTCPeerConnection! // Thread-Safety: accessed on the background treadh and on the main thread
    private var negotiating: Bool
    private var recoveryWorkItem: DispatchWorkItem!
    private var recoveryDelay: Int = 0
    private var recoveryStartTimestamp: Int64!
    private var httpPost: URLSessionDataTask!
    private var audioTransceiver: RTCRtpTransceiver!
    private var videoTransceiver: RTCRtpTransceiver!
    private var audioBuffer: MediaStreamAudioBuffer!
    private var videoBuffer: MediaStreamVideoBuffer!
    private var stream: MediaStream!
    private var destroyed: Bool = false

    private var statisticsUpdatingWorkItem: DispatchWorkItem!
    private var oldStatistics: [String: Int64]!
    private var audioTotalDuration: Int64
    private var audioTotalRecoveryDuration: Int64
    private var audioTotalSilenceDuration: Int64
    private var videoTotalDuration: Int64
    private var videoTotalRecoveryDuration: Int64
    private var videoTotalFreezesDuration: Int64
    private var transports: [String]

    init(_ session: ConferenceSession, _ mediaURI: String) {
        self.session = session
        self.publishURI = mediaURI + "/publish"
        self.unpublishURI = mediaURI + "/unpublish"
        self.negotiating = false
        self.audioTotalDuration = 0
        self.audioTotalRecoveryDuration = 0
        self.audioTotalSilenceDuration = 0
        self.videoTotalDuration = 0
        self.videoTotalRecoveryDuration = 0
        self.videoTotalFreezesDuration = 0
        self.transports = []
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
            self.stream = stream
            if (stream != nil) {
                stream.addAudioConsumer(self, 1.0)
                stream.addVideoConsumer(self)
            }
        }
    }

    func isSendingAudio() -> Bool {
        return audioBuffer != nil
    }

    func isSendingVideo() -> Bool {
        return videoBuffer != nil
    }

    func destroy() {
        destroyed = true
        release()
        audioBuffer = nil
        videoBuffer = nil
        if (stream != nil) {
            stream.removeAudioConsumer(self)
            stream.removeVideoConsumer(self)
            stream = nil
        }
        audioTotalDuration = 0
        audioTotalRecoveryDuration = 0
        audioTotalSilenceDuration = 0
        videoTotalDuration = 0
        videoTotalRecoveryDuration = 0
        videoTotalFreezesDuration = 0
        transports.removeAll()
    }

    func onAudioBuffer(_ audioBuffer: MediaStreamAudioBuffer!, _ supplier: MediaStream) {
        if (!destroyed) {
            if (self.audioBuffer !== audioBuffer) {
                self.audioBuffer = audioBuffer
                if (isSendingAudio() || isSendingVideo()) {
                    acquire()
                } else {
                    release()
                }
            }
        }
    }

    func onVideoBuffer(_ videoBuffer: MediaStreamVideoBuffer!, _ supplier: MediaStream) {
        if (!destroyed) {
            if (self.videoBuffer !== videoBuffer) {
                self.videoBuffer = videoBuffer
                if (isSendingVideo() || isSendingAudio()) {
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
                                    if (self.isSendingAudio()) {
                                        self.audioTotalRecoveryDuration += dT
                                    }
                                    if (self.isSendingVideo()) {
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
                                                            self.session.newHttpPost(self.publishURI, requestDTO, { httpPost in self.httpPost = httpPost }).then({ responseDTO in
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
            audioTransceiver = pc.addTransceiver(of: .audio, init: createAudioTransceiverInit())
            videoTransceiver = pc.addTransceiver(of: .video, init: createVideoTransceiverInit())
            if (statisticsUpdatingWorkItem == nil) {
                oldStatistics = nil
                updateStatistics()
                statisticsUpdatingWorkItem = session.scheduleOnMainThreadWithFixedDelay({ self.updateStatistics() }, 1000)
            }
        }
        if (isSendingAudio()) {
            audioTransceiver.sender.track = audioBuffer.getTrack()
            audioTransceiver.direction = .sendOnly
            configureAudioTransceiver()
        } else {
            audioTransceiver.sender.track = nil
            audioTransceiver.direction = .inactive
        }
        if (isSendingVideo()) {
            videoTransceiver.sender.track = videoBuffer.getTrack()
            videoTransceiver.direction = .sendOnly
            configureVideoTransceiver()
        } else {
            videoTransceiver.sender.track = nil
            videoTransceiver.direction = .inactive
        }
    }

    private func release() {
        abort()
        if (!destroyed) {
            session.newHttpPost(unpublishURI, [:], { httpPost in self.httpPost = httpPost })
        }
        if (statisticsUpdatingWorkItem != nil) {
            statisticsUpdatingWorkItem.cancel()
            statisticsUpdatingWorkItem = nil
        }
        recoveryDelay = 0
        recoveryStartTimestamp = nil
    }

    private func abort() {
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
        newStatistics["audioBytesSent"] = 0
        newStatistics["audioPacketSendDelay"] = 0
        newStatistics["audioPacketsSent"] = 0
        newStatistics["audioPacketsLost"] = 0
        newStatistics["audioLevel"] = 0
        newStatistics["audioSamplesSent"] = 0
        newStatistics["videoBytesSent"] = 0
        newStatistics["videoPacketSendDelay"] = 0
        newStatistics["videoPacketsSent"] = 0
        newStatistics["videoPacketsLost"] = 0
        newStatistics["videoWidth"] = 0
        newStatistics["videoHeight"] = 0
        newStatistics["videoFramesSent"] = 0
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
                        var audioOutboundRtp: RTCStatistics! = nil
                        var videoOutboundRtp: RTCStatistics! = nil
                        var audioRemoteInboundRtp: RTCStatistics! = nil
                        var videoRemoteInboundRtp: RTCStatistics! = nil
                        var audioTrack: RTCStatistics! = nil
                        var videoTrack: RTCStatistics! = nil
                        var audioSource: RTCStatistics! = nil
                        var videoSource: RTCStatistics! = nil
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
                                case "audio-outbound-rtp":
                                    audioOutboundRtp = stats
                                case "video-outbound-rtp":
                                    videoOutboundRtp = stats
                                case "audio-remote-inbound-rtp":
                                    audioRemoteInboundRtp = stats
                                case "video-remote-inbound-rtp":
                                    videoRemoteInboundRtp = stats
                                case "audio-track":
                                    audioTrack = stats
                                case "video-track":
                                    videoTrack = stats
                                case "audio-media-source":
                                    audioSource = stats
                                case "video-media-source":
                                    videoSource = stats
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
                        if (audioOutboundRtp != nil) {
                            newStatistics["audioBytesSent"] = (audioOutboundRtp.values["bytesSent"] as! Int64)
                            newStatistics["audioPacketSendDelay"] = 0 // TODO: Replace with `totalPacketSendDelay` when it is added
                            newStatistics["audioPacketsSent"] = (audioOutboundRtp.values["packetsSent"] as! Int64)
                        }
                        if (audioRemoteInboundRtp != nil) {
                            newStatistics["audioPacketsLost"] = (audioRemoteInboundRtp.values["packetsLost"] as! Int64)
                        }
                        if (audioSource != nil) {
                            if (audioSource.values["audioLevel"] != nil) { // FIXME: During recovery `audioSource` might have no `audioLevel` property
                                newStatistics["audioLevel"] = Int64(audioSource.values["audioLevel"] as! Double * 100)
                            }
                            if (audioSource.values["totalSamplesDuration"] != nil) { // FIXME: During recovery `audioSource` might have no `totalSamplesDuration` property
                                newStatistics["audioSamplesSent"] = Int64(audioSource.values["totalSamplesDuration"] as! Double * 48000)
                            }
                        }
                        if (videoOutboundRtp != nil) {
                            newStatistics["videoBytesSent"] = (videoOutboundRtp.values["bytesSent"] as! Int64)
                            newStatistics["videoPacketSendDelay"] = Int64(videoOutboundRtp.values["totalPacketSendDelay"] as! Double * 1000)
                            newStatistics["videoPacketsSent"] = (videoOutboundRtp.values["packetsSent"] as! Int64)
                        }
                        if (videoRemoteInboundRtp != nil) {
                            newStatistics["videoPacketsLost"] = (videoRemoteInboundRtp.values["packetsLost"] as! Int64)
                        }
                        if (videoTrack != nil) {
                            if (videoTrack.values["frameWidth"] != nil) {
                                newStatistics["videoWidth"] = (videoTrack.values["frameWidth"] as! Int64)
                            }
                            if (videoTrack.values["frameHeight"] != nil) {
                                newStatistics["videoHeight"] = (videoTrack.values["frameHeight"] as! Int64)
                            }
                            newStatistics["videoFramesSent"] = (videoTrack.values["framesSent"] as! Int64)
                        }
                    }
                    let dT = Double(newStatistics["timestamp"]! - self.oldStatistics["timestamp"]!) / 1000.0
                    var audioStatistics = MediaStreamAudioStatistics(0, 0, 0, 0, 0, 0, self.audioTotalDuration, self.audioTotalRecoveryDuration, self.audioTotalSilenceDuration, self.transports)
                    var videoStatistics = MediaStreamVideoStatistics(0, 0, 0, 0, 0, 0, 0, self.videoTotalDuration, self.videoTotalRecoveryDuration, self.videoTotalFreezesDuration, self.transports)
                    if (self.isSendingAudio()) {
                        self.audioTotalDuration += currentTimestamp - self.oldStatistics["timestamp"]!
                        if (self.recoveryStartTimestamp != nil) {
                            self.audioTotalRecoveryDuration += currentTimestamp - max(self.recoveryStartTimestamp, self.oldStatistics["timestamp"]!)
                        }
                        audioStatistics = MediaStreamAudioStatistics(Int32(newStatistics["roundTripTime"]!),
                                                                     Double(newStatistics["audioBytesSent"]! - self.oldStatistics["audioBytesSent"]!) * 8.0 / dT,
                                                                     Double(newStatistics["audioPacketSendDelay"]! - self.oldStatistics["audioPacketSendDelay"]!) * 1.0 / Double(newStatistics["audioPacketsSent"]! - self.oldStatistics["audioPacketsSent"]!),
                                                                     Double(newStatistics["audioPacketsLost"]! - self.oldStatistics["audioPacketsLost"]!) * 100.0 / Double(newStatistics["audioPacketsSent"]! - self.oldStatistics["audioPacketsSent"]! + newStatistics["audioPacketsLost"]! - self.oldStatistics["audioPacketsLost"]!),
                                                                     Int32(newStatistics["audioLevel"]!),
                                                                     Double(newStatistics["audioSamplesSent"]! - self.oldStatistics["audioSamplesSent"]!) / dT,
                                                                     self.audioTotalDuration,
                                                                     self.audioTotalRecoveryDuration,
                                                                     self.audioTotalSilenceDuration,
                                                                     self.transports)
                    }
                    if (self.isSendingVideo()) {
                        self.videoTotalDuration += currentTimestamp - self.oldStatistics["timestamp"]!
                        if (self.recoveryStartTimestamp != nil) {
                            self.videoTotalRecoveryDuration += currentTimestamp - max(self.recoveryStartTimestamp, self.oldStatistics["timestamp"]!)
                        }
                        videoStatistics = MediaStreamVideoStatistics(Int32(newStatistics["roundTripTime"]!),
                                                                     Double(newStatistics["videoBytesSent"]! - self.oldStatistics["videoBytesSent"]!) * 8.0 / dT,
                                                                     Double(newStatistics["videoPacketSendDelay"]! - self.oldStatistics["videoPacketSendDelay"]!) * 1.0 / Double(newStatistics["videoPacketsSent"]! - self.oldStatistics["videoPacketsSent"]!),
                                                                     Double(newStatistics["videoPacketsLost"]! - self.oldStatistics["videoPacketsLost"]!) * 100.0 / Double(newStatistics["videoPacketsSent"]! - self.oldStatistics["videoPacketsSent"]! + newStatistics["videoPacketsLost"]! - self.oldStatistics["videoPacketsLost"]!),
                                                                     Int32(newStatistics["videoWidth"]!),
                                                                     Int32(newStatistics["videoHeight"]!),
                                                                     Double(newStatistics["videoFramesSent"]! - self.oldStatistics["videoFramesSent"]!) / dT,
                                                                     self.videoTotalDuration,
                                                                     self.videoTotalRecoveryDuration,
                                                                     self.videoTotalFreezesDuration,
                                                                     self.transports)
                    }
                    self.stream.onAudioStatistics(self, audioStatistics)
                    self.stream.onVideoStatistics(self, videoStatistics)
                    self.oldStatistics = newStatistics
                }
            })
        }
    }

    private func createAudioTransceiverInit() -> RTCRtpTransceiverInit {
        let audioInit = RTCRtpTransceiverInit()
        audioInit.direction = .inactive
        return audioInit
    }

    private func createVideoTransceiverInit() -> RTCRtpTransceiverInit {
        let highRtpEncodingParameters = RTCRtpEncodingParameters()
        highRtpEncodingParameters.rid = "h"
        highRtpEncodingParameters.isActive = false
        highRtpEncodingParameters.scaleResolutionDownBy = 1.0
        highRtpEncodingParameters.bitratePriority = 1.0
        highRtpEncodingParameters.networkPriority = .low
        let mediumRtpEncodingParameters = RTCRtpEncodingParameters()
        mediumRtpEncodingParameters.rid = "m"
        mediumRtpEncodingParameters.isActive = false
        mediumRtpEncodingParameters.scaleResolutionDownBy = 2.0
        mediumRtpEncodingParameters.bitratePriority = 1.0
        mediumRtpEncodingParameters.networkPriority = .low
        let lowRtpEncodingParameters = RTCRtpEncodingParameters()
        lowRtpEncodingParameters.rid = "l"
        lowRtpEncodingParameters.isActive = false
        lowRtpEncodingParameters.scaleResolutionDownBy = 4.0
        lowRtpEncodingParameters.bitratePriority = 1.0
        lowRtpEncodingParameters.networkPriority = .low
        let videoTransceiverInit = RTCRtpTransceiverInit()
        videoTransceiverInit.direction = .inactive
        videoTransceiverInit.sendEncodings = [ lowRtpEncodingParameters, mediumRtpEncodingParameters, highRtpEncodingParameters ]
        return videoTransceiverInit
    }

    private func configureAudioTransceiver() {}

    private func configureVideoTransceiver() {
        let parameters = videoTransceiver.sender.parameters
        var p: Decimal = 0
        for i in 0..<videoBuffer.getAdaptivity() {
            p += pow(4, i)
        }
        for i in 0..<parameters.encodings.count {
            parameters.encodings[i].isActive = false
            parameters.encodings[i].scaleResolutionDownBy = Decimal(videoBuffer.getScale()) * pow(2, parameters.encodings.count - 1 - i) as NSNumber
            parameters.encodings[i].maxBitrateBps = 0
        }
        var totalMaxBitrate: Decimal = 0
        for i in (0..<videoBuffer.getAdaptivity()).reversed() {
            let maxBitrate = Decimal(videoBuffer.getBitrate()) / p * pow(4, videoBuffer.getAdaptivity() - 1 - i)
            totalMaxBitrate += maxBitrate
            if (i == videoBuffer.getAdaptivity() - 1 || totalMaxBitrate <= Decimal(stream.getMaxVideoBitrate())) {
                let j = parameters.encodings.count - 1 - i
                parameters.encodings[j].isActive = true
                parameters.encodings[j].maxBitrateBps = maxBitrate as NSNumber
            }
        }
        // FIXME: In case of CPU overloading we prefer VP8 encoder to maintain resolution because otherwise if `scale`
        // didn't equal `1.0` the encoder would fail during the reinitialization due to
        // <https://webrtc.googlesource.com/src/+/master/modules/video_coding/utility/simulcast_utility.cc#42>.
        parameters.degradationPreference = RTCDegradationPreference.maintainResolution.rawValue as NSNumber
        videoTransceiver.sender.parameters = parameters
    }

    private func fixLocalSdp(_ localSdp: String) -> String {
        var localSdpSections = localSdp.replacingOccurrences(of: "\r\na=candidate:.*", with: "", options: .regularExpression)
                                       .replacingOccurrences(of: "\r\nm=", with: "\r\n\0m=").components(separatedBy: "\0")
        for i in  0..<localSdpSections.count {
            if (localSdpSections[i].starts(with: "m=video")) {
                // FIXME: Mind API doesn't support switching simulcast on/off on the fly, but WebRTC library doesn't
                // add simulcast attributes to video sections which are initialized in `inactive` state, that's why we
                // have to add all necessary simulcast attributes to the offer SDP, if they are missing.
                if (!localSdpSections[i].contains("\r\na=simulcast")) {
                    localSdpSections[i] = localSdpSections[i] + "a=rid:h send\r\na=rid:m send\r\na=rid:l send\r\na=simulcast:send h;~m;~l\r\n";
                }
                // FIXME: According to <https://tools.ietf.org/html/draft-ietf-mmusic-sdp-simulcast-14#section-5.2>
                // RIDs in `a=simulcast` attribute should be listed in order of preference (from the most preferred to
                // the least preferred), but WebRTC library supports only reverse order and any attempt to use the
                // order described in the RFC, would end up with a failure of VP8 encoder during initialization due to
                // <https://webrtc.googlesource.com/src/+/master/modules/video_coding/utility/simulcast_utility.cc#42>.
                // That's why we have to reverse RIDs in local SDP before sending it to Mind API.
                localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=simulcast:send (~?l);(~?m);(~?h)", with: "\r\na=simulcast:send $3;$2;$1", options: .regularExpression)
            }
        }
        return localSdpSections.joined()
    }

    private func fixRemoteSdp(_ remoteSdp: String, _ localSdp: String) -> String {
        var remoteSdpSections = remoteSdp.replacingOccurrences(of: "\r\nm=", with: "\r\n\0m=").components(separatedBy: "\0")
        var localSdpSections = localSdp.replacingOccurrences(of: "\r\nm=", with: "\r\n\0m=").components(separatedBy: "\0")
        for i in  0..<remoteSdpSections.count {
            if (remoteSdpSections[i].starts(with: "m=video")) {
                // FIXME: Mind API doesn't support switching simulcast on/off on the fly, but WebRTC library doesn't
                // add simulcast attributes to video sections which are initialized in `inactive` state, that's why we
                // have to remove all simulcast attributes from the answer SDP, if thew were added to the offer SDP.
                if (!localSdpSections[i].contains("\r\na=simulcast")) {
                    remoteSdpSections[i] = remoteSdpSections[i].replacingOccurrences(of: "\r\na=(rid:[hml]|simulcast).*", with: "", options: .regularExpression)
                }
                // FIXME: According to <https://tools.ietf.org/html/draft-ietf-mmusic-sdp-simulcast-14#section-5.2>
                // RIDs in `a=simulcast` attribute should be listed in order of preference (from the most preferred to
                // the least preferred), but WebRTC library supports only reverse order and any attempt to use the
                // order described in the RFC, would end up with a failure of VP8 encoder during initialization due to
                // <https://webrtc.googlesource.com/src/+/master/modules/video_coding/utility/simulcast_utility.cc#42>.
                // That's why we have to reverse RIDs in remote SDP after receiving it from Mind API.
                remoteSdpSections[i] = remoteSdpSections[i].replacingOccurrences(of: "\r\na=simulcast:recv (~?h);(~?m);(~?l)", with: "\r\na=simulcast:recv $3;$2;$1", options: .regularExpression)
            }
        }
        return remoteSdpSections.joined()
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }

    static func == (lhs: WebRtcConnection, rhs: WebRtcConnection) -> Bool {
        return ObjectIdentifier(lhs) == ObjectIdentifier(rhs)
    }

}
