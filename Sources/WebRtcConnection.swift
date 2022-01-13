import Promises
import WebRTC

// Thread-Safety: any public method can be called on the main thread only
class WebRtcConnection: MediaStreamAudioConsumer, MediaStreamVideoConsumer, MediaStreamAudioSupplier, MediaStreamVideoSupplier, Hashable {

    // Thread-Safety: all methods of `session` except `executeOnMainThread` are accessed on the main thread only
    private let session: ConferenceSession

    // Thread-Safety: accessed on the main thread only
    private var pc: RTCPeerConnection! // Thread-Safety: accessed on the background thread and on the main thread
    private var localSdp: String!
    private var remoteSdp: String!
    private var pendingNegotiations: Int32
    private var failureTimestamp: Int64!
    private var httpPost: URLSessionDataTask!
    private var dataChannel: RTCDataChannel!
    private var dataChannelOpened: Bool
    private var primaryAudioTransceiver: RTCRtpTransceiver!
    private var primaryVideoTransceiver: RTCRtpTransceiver!
    private var primaryAudioBuffer: MediaStreamAudioBuffer!
    private var primaryVideoBuffer: MediaStreamVideoBuffer!
    private var primaryStream: MediaStream!
    private var secondaryAudioTransceiver: RTCRtpTransceiver!
    private var secondaryVideoTransceiver: RTCRtpTransceiver!
    private var secondaryAudioBuffer: MediaStreamAudioBuffer!
    private var secondaryVideoBuffer: MediaStreamVideoBuffer!
    private var secondaryStream: MediaStream!
    private var destroyed: Bool = false

    private var statisticsUpdatingWorkItem: DispatchWorkItem!
    private var oldStatistics: [String: Int64]!
    private var primaryAudioTotalDuration: Int64
    private var primaryAudioTotalRecoveryDuration: Int64
    private var primaryAudioTotalSilenceDuration: Int64
    private var primaryVideoTotalDuration: Int64
    private var primaryVideoTotalRecoveryDuration: Int64
    private var primaryVideoTotalFreezesDuration: Int64
    private var secondaryAudioTotalDuration: Int64
    private var secondaryAudioTotalRecoveryDuration: Int64
    private var secondaryAudioTotalSilenceDuration: Int64
    private var secondaryVideoTotalDuration: Int64
    private var secondaryVideoTotalRecoveryDuration: Int64
    private var secondaryVideoTotalFreezesDuration: Int64
    private var transports: [String]

    private var transmissions: [WebRtcTransmission]

    init(_ session: ConferenceSession) {
        self.session = session
        self.pendingNegotiations = 0
        self.dataChannelOpened = false
        self.primaryAudioTotalDuration = 0
        self.primaryAudioTotalRecoveryDuration = 0
        self.primaryAudioTotalSilenceDuration = 0
        self.primaryVideoTotalDuration = 0
        self.primaryVideoTotalRecoveryDuration = 0
        self.primaryVideoTotalFreezesDuration = 0
        self.secondaryAudioTotalDuration = 0
        self.secondaryAudioTotalRecoveryDuration = 0
        self.secondaryAudioTotalSilenceDuration = 0
        self.secondaryVideoTotalDuration = 0
        self.secondaryVideoTotalRecoveryDuration = 0
        self.secondaryVideoTotalFreezesDuration = 0
        self.transports = []
        self.transmissions = []
    }

    var onOpened: (() -> Void) = {}

    var onMessageReceived: ((String) -> Void) = { message in }

    var onFailed: ((Error) -> Void) = { error in }

    var onClosed: ((Int) -> Void) = { code in }

    func open() {
        let onFailed: ((Error) -> Void) = { error in
            self.abort()
            if (self.failureTimestamp == nil) {
                self.failureTimestamp = Int64(Date().timeIntervalSince1970 * 1000)
            }
            self.onFailed(error)
        }
        if (pc == nil) {
            pc = MindSDK.createPeerConnection()
            let PC = pc
            pc.onConnectionStateChange = { connectionState in
                self.session.executeOnMainThread {
                    if (self.pc === PC) {
                        switch (connectionState) {
                            // TODO: We should ignore "connected" which was faired after "disconnected" (i.e. without "failed" or "new")
                            case .connected:
                                if (self.failureTimestamp != nil) {
                                    let dT = Int64(Date().timeIntervalSince1970 * 1000) - max(self.failureTimestamp, self.oldStatistics["timestamp"]!)
                                    if (self.isSendingPrimaryAudio()) {
                                        self.primaryAudioTotalRecoveryDuration += dT
                                    }
                                    if (self.isSendingPrimaryVideo()) {
                                        self.primaryVideoTotalRecoveryDuration += dT
                                    }
                                    if (self.isSendingSecondaryAudio()) {
                                        self.secondaryAudioTotalRecoveryDuration += dT
                                    }
                                    if (self.isSendingSecondaryVideo()) {
                                        self.secondaryVideoTotalRecoveryDuration += dT
                                    }
                                    self.failureTimestamp = nil
                                }
                            case .failed:
                                onFailed(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Connection failed"]))
                            default:
                                break
                        }
                    }
                }
            }
            pc.onRenegotiationNeeded = {
                self.session.executeOnMainThread {
                    if (self.pc === PC) {
                        self.pendingNegotiations+=1
                        if (self.pendingNegotiations == 1) {
                            self.pc.offer(for: RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil), completionHandler: { description, error in
                                self.session.executeOnMainThread {
                                    if (self.pc === PC) {
                                        if let error = error {
                                            self.session.executeOnMainThread {
                                                onFailed(error)
                                            }
                                        } else {
                                            let localSdp = self.enableRedForOpus(description!.sdp)
                                            self.localSdp = self.fixLocalSdp(localSdp)
                                            DispatchQueue.global(qos: .background).async {
                                                if (self.pc === PC) {
                                                    self.pc.setLocalDescription(RTCSessionDescription(type: .offer, sdp: localSdp), completionHandler: { error in
                                                        self.session.executeOnMainThread {
                                                            if (self.pc === PC) {
                                                                if let error = error {
                                                                    onFailed(error)
                                                                } else {
                                                                    let requestDTO = [ "sdp": self.localSdp ]
                                                                    self.session.newHttpPost("/", requestDTO, { httpPost in self.httpPost = httpPost }).then({ responseDTO in
                                                                        if (self.pc === PC) {
                                                                            self.remoteSdp = responseDTO["sdp"] as? String
                                                                            let remoteSdp = self.fixRemoteSdp(self.remoteSdp, self.pc.localDescription!.sdp)
                                                                            let description = RTCSessionDescription(type: .answer, sdp: remoteSdp)
                                                                            DispatchQueue.global(qos: .background).async {
                                                                                if (self.pc === PC) {
                                                                                    self.pc.setRemoteDescription(description, completionHandler: { error in
                                                                                        self.session.executeOnMainThread {
                                                                                            if (self.pc === PC) {
                                                                                                if let error = error {
                                                                                                    onFailed(error)
                                                                                                } else {
                                                                                                    self.pendingNegotiations-=1
                                                                                                    if (self.pendingNegotiations > 0) {
                                                                                                        self.pendingNegotiations = 0
                                                                                                        self.pc.onRenegotiationNeeded()
                                                                                                    }
                                                                                                }
                                                                                            }
                                                                                        }
                                                                                    })
                                                                                }
                                                                            }
                                                                        }
                                                                    }).catch({ error in
                                                                        if (self.pc === PC) {
                                                                            onFailed(error)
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
                                }
                            })
                        }
                    }
                }
            }
            dataChannel = pc.createDataChannel("", createDataChannelInit())
            dataChannel.onStateChange = { state in
                self.session.executeOnMainThread {
                    if (self.pc === PC) {
                        switch state {
                            case .open:
                                self.dataChannelOpened = true
                                self.open()
                                self.onOpened()
                            case .closed:
                                if (self.pc != nil) {
                                    onFailed(NSError(domain: "MindSDK", code: 0, userInfo: [NSLocalizedDescriptionKey : "Data channel closed without closing code"]))
                                }
                            default:
                                break
                        }
                    }
                }
            }
            dataChannel.onMessage = { buffer in
                if (!buffer.isBinary) {
                    let message = String(data: buffer.data, encoding: String.Encoding.utf8)!
                    self.session.executeOnMainThread {
                        if (self.pc === PC) {
                            if (message == "4000" || message == "4001") {
                                self.onClosed(Int(message)!)
                            } else {
                                self.onMessageReceived(message)
                            }
                        }
                    }
                }
            }
            if (statisticsUpdatingWorkItem == nil) {
                for transmission in transmissions {
                    if (transmission.getAudioConsumer() != nil || transmission.getVideoConsumer() != nil) {
                        let stream = transmission.getAudioConsumer() != nil ? transmission.getAudioConsumer()! : transmission.getVideoConsumer()!
                        stream.resetStatistics()
                    }
                }
                oldStatistics = nil
                updateStatistics()
                statisticsUpdatingWorkItem = session.scheduleOnMainThreadWithFixedDelay({ self.updateStatistics() }, 1000)
            }
        }
        if (dataChannelOpened) {
            if (primaryAudioTransceiver == nil) {
                primaryAudioTransceiver = pc.addTransceiver(of: .audio, init: createAudioTransceiverInit())
            }
            if (primaryVideoTransceiver == nil) {
                primaryVideoTransceiver = pc.addTransceiver(of: .video, init: createVideoTransceiverInit())
            }
            if (secondaryAudioTransceiver == nil) {
                secondaryAudioTransceiver = pc.addTransceiver(of: .audio, init: createAudioTransceiverInit())
            }
            if (secondaryVideoTransceiver == nil) {
                secondaryVideoTransceiver = pc.addTransceiver(of: .video, init: createVideoTransceiverInit())
            }
            if (isSendingPrimaryAudio()) {
                primaryAudioTransceiver.setDirection(.sendOnly, error: nil)
                primaryAudioTransceiver.sender.track = primaryAudioBuffer.getTrack()
                configureAudioTransceiver(primaryAudioTransceiver, primaryAudioBuffer, primaryStream)
            } else {
                primaryAudioTransceiver.setDirection(.inactive, error: nil)
                primaryAudioTransceiver.sender.track = nil
            }
            if (isSendingPrimaryVideo()) {
                primaryVideoTransceiver.setDirection(.sendOnly, error: nil)
                primaryVideoTransceiver.sender.track = primaryVideoBuffer.getTrack()
                configureVideoTransceiver(primaryVideoTransceiver, primaryVideoBuffer, primaryStream)
            } else {
                primaryVideoTransceiver.setDirection(.inactive, error: nil)
                primaryVideoTransceiver.sender.track = nil
            }
            if (isSendingSecondaryAudio()) {
                secondaryAudioTransceiver.setDirection(.sendOnly, error: nil)
                secondaryAudioTransceiver.sender.track = secondaryAudioBuffer.getTrack()
                configureAudioTransceiver(secondaryAudioTransceiver, secondaryAudioBuffer, secondaryStream)
            } else {
                secondaryAudioTransceiver.setDirection(.inactive, error: nil)
                secondaryAudioTransceiver.sender.track = nil
            }
            if (isSendingSecondaryVideo()) {
                secondaryVideoTransceiver.setDirection(.sendOnly, error: nil)
                secondaryVideoTransceiver.sender.track = secondaryVideoBuffer.getTrack()
                configureVideoTransceiver(secondaryVideoTransceiver, secondaryVideoBuffer, secondaryStream)
            } else {
                secondaryVideoTransceiver.setDirection(.inactive, error: nil)
                secondaryVideoTransceiver.sender.track = nil
            }
            let inactive = RTCRtpTransceiverInit()
            inactive.direction = .inactive
            for transmission in transmissions {
                if (transmission.getAudioTransceiver() == nil) {
                    transmission.setAudioTransceiver(pc.addTransceiver(of: .audio, init: inactive))
                }
                if (transmission.getVideoTransceiver() == nil) {
                    transmission.setVideoTransceiver(pc.addTransceiver(of: .video, init: inactive))
                }
                if (transmission.getAudioConsumer() != nil) {
                    if (transmission.getAudioTransceiver().direction != .recvOnly) {
                        transmission.getAudioTransceiver().setDirection(.recvOnly, error: nil)
                        transmission.getAudioConsumer().onAudioBuffer(MediaStreamAudioBuffer(transmission.getAudioTransceiver().receiver.track as! RTCAudioTrack, true))
                    }
                } else {
                    transmission.getAudioTransceiver().setDirection(.inactive, error: nil)
                }
                if (transmission.getVideoConsumer() != nil) {
                    if (transmission.getVideoTransceiver().direction != .recvOnly) {
                        transmission.getVideoTransceiver().setDirection(.recvOnly, error: nil)
                        transmission.getVideoConsumer().onVideoBuffer(MediaStreamVideoBuffer(transmission.getVideoTransceiver().receiver.track as! RTCVideoTrack, true, Int.max, 1, 1.0))
                    }
                } else {
                    transmission.getVideoTransceiver().setDirection(.inactive, error: nil)
                }
            }
        }
    }

    func close() {
        destroyed = true
        abort()
        if (statisticsUpdatingWorkItem != nil) {
            statisticsUpdatingWorkItem.cancel()
            statisticsUpdatingWorkItem = nil
        }
        failureTimestamp = nil
        primaryAudioBuffer = nil
        primaryVideoBuffer = nil
        if (primaryStream != nil) {
            primaryStream.removeAudioConsumer(self)
            primaryStream.removeVideoConsumer(self)
            primaryStream = nil
        }
        secondaryAudioBuffer = nil
        secondaryVideoBuffer = nil
        if (secondaryStream != nil) {
            secondaryStream.removeAudioConsumer(self)
            secondaryStream.removeVideoConsumer(self)
            secondaryStream = nil
        }
        primaryAudioTotalDuration = 0
        primaryAudioTotalRecoveryDuration = 0
        primaryAudioTotalSilenceDuration = 0
        primaryVideoTotalDuration = 0
        primaryVideoTotalRecoveryDuration = 0
        primaryVideoTotalFreezesDuration = 0
        secondaryAudioTotalDuration = 0
        secondaryAudioTotalRecoveryDuration = 0
        secondaryAudioTotalSilenceDuration = 0
        secondaryVideoTotalDuration = 0
        secondaryVideoTotalRecoveryDuration = 0
        secondaryVideoTotalFreezesDuration = 0
        transports.removeAll()
    }

    func getPrimaryMediaStream() -> MediaStream! {
        return primaryStream
    }

    func setPrimaryMediaStream(_ primaryStream: MediaStream!) {
        if (destroyed) {
            preconditionFailure("WebRTC connection has been already destroyed")
        }
        if (self.primaryStream !== primaryStream) {
            if (self.primaryStream != nil) {
                self.primaryStream.removeAudioConsumer(self)
                self.primaryStream.removeVideoConsumer(self)
            }
            self.primaryStream = primaryStream
            if (primaryStream != nil) {
                primaryStream.addAudioConsumer(self, 1.0)
                primaryStream.addVideoConsumer(self)
            }
        }
    }

    func isSendingPrimaryAudio() -> Bool {
        return primaryAudioBuffer != nil
    }

    func isSendingPrimaryVideo() -> Bool {
        return primaryVideoBuffer != nil
    }

    func getSecondaryMediaStream() -> MediaStream! {
        return secondaryStream
    }

    func setSecondaryMediaStream(_ secondaryStream: MediaStream!) {
        if (destroyed) {
            preconditionFailure("WebRTC connection has been already destroyed")
        }
        if (self.secondaryStream !== secondaryStream) {
            if (self.secondaryStream != nil) {
                self.secondaryStream.removeAudioConsumer(self)
                self.secondaryStream.removeVideoConsumer(self)
            }
            self.secondaryStream = secondaryStream
            if (secondaryStream != nil) {
                secondaryStream.addAudioConsumer(self, 1.0)
                secondaryStream.addVideoConsumer(self)
            }
        }
    }

    func isSendingSecondaryAudio() -> Bool {
        return secondaryAudioBuffer != nil
    }

    func isSendingSecondaryVideo() -> Bool {
        return secondaryVideoBuffer != nil
    }

    func onAudioBuffer(_ audioBuffer: MediaStreamAudioBuffer!, _ supplier: MediaStream) {
        if (!destroyed) {
            if (supplier === primaryStream) {
                if (primaryAudioBuffer !== audioBuffer) {
                    primaryAudioBuffer = audioBuffer
                    open()
                }
            }
            if (supplier == secondaryStream) {
                if (secondaryAudioBuffer !== audioBuffer) {
                    secondaryAudioBuffer = audioBuffer
                    open()
                }
            }
        }
    }

    func onVideoBuffer(_ videoBuffer: MediaStreamVideoBuffer!, _ supplier: MediaStream) {
        if (!destroyed) {
            if (supplier === primaryStream) {
                if (primaryVideoBuffer !== videoBuffer) {
                    primaryVideoBuffer = videoBuffer
                    open()
                }
            }
            if (supplier === secondaryStream) {
                if (secondaryVideoBuffer !== videoBuffer) {
                    secondaryVideoBuffer = videoBuffer
                    open()
                }
            }
        }
    }

    func addAudioConsumer(_ consumer: MediaStream) {
        if (!destroyed) {
            let transmission = getTransmission(consumer)
            transmission.setAudioConsumer(consumer)
            open()
        }
    }

    func removeAudioConsumer(_ consumer: MediaStream) {
        if (!destroyed) {
            let transmission = getTransmission(consumer)
            transmission.setAudioConsumer(nil)
            consumer.onAudioBuffer(nil)
            open()
        }
    }

    func addVideoConsumer(_ consumer: MediaStream) {
        if (!destroyed) {
            let transmission = getTransmission(consumer)
            // The same video consumer can be passed into this method multiple times only if its "max video bitrate"
            // have changed, and in such situation we have to trigger "SDP renegotiation" on our own (i.e. manually).
            if (transmission.getVideoConsumer() == consumer && pc != nil) {
                pc.onRenegotiationNeeded()
            }
            transmission.setVideoConsumer(consumer)
            open()
        }
    }

    func removeVideoConsumer(_ consumer: MediaStream) {
        if (!destroyed) {
            let transmission = getTransmission(consumer)
            transmission.setVideoConsumer(nil)
            consumer.onVideoBuffer(nil)
            open()
        }
    }

    private func getTransmission(_ stream: MediaStream!) -> WebRtcTransmission {
        for transmission in transmissions {
            if (transmission.getAudioConsumer() === stream || transmission.getVideoConsumer() === stream) {
                return transmission
            }
        }
        for transmission in transmissions {
            if (transmission.getAudioConsumer() == nil && transmission.getVideoConsumer() == nil) {
                return transmission
            }
        }
        let transmission = WebRtcTransmission()
        transmissions.append(transmission)
        return transmission
    }

    private func abort() {
        pendingNegotiations = 0
        if (dataChannel != nil) {
            if (destroyed) {
                dataChannel.close()
            }
            dataChannel = nil
            dataChannelOpened = false
        }
        if (pc != nil) {
            let pc = self.pc!
            // We close PeerConnection on the background thread (i.e. out of the main thread) because it the closing could take significant amount of time (several hundreds ms).
            DispatchQueue.global(qos: .background).async { pc.close() }
            self.pc = nil
            localSdp = nil
            remoteSdp = nil
            primaryAudioTransceiver = nil
            primaryVideoTransceiver = nil
            secondaryAudioTransceiver = nil
            secondaryVideoTransceiver = nil
            for transmission in transmissions {
                if (transmission.getAudioConsumer() != nil) {
                    transmission.getAudioConsumer().onAudioBuffer(nil)
                }
                if (transmission.getVideoConsumer() != nil) {
                    transmission.getVideoConsumer().onVideoBuffer(nil)
                }
                transmission.setAudioTransceiver(nil)
                transmission.setVideoTransceiver(nil)
            }

        }
        if (httpPost != nil) {
            httpPost.cancel()
            httpPost = nil
        }
        if (oldStatistics != nil) {
            for transmission in transmissions {
                if (transmission.getAudioConsumer() != nil || transmission.getVideoConsumer() != nil) {
                    let stream = transmission.getAudioConsumer() != nil ? transmission.getAudioConsumer()! : transmission.getVideoConsumer()!
                    stream.resetStatistics()
                }
            }
            oldStatistics = nil
            updateStatistics()
        }
    }

    private func updateStatistics() {
        var newStatistics: [String: Int64] = [:]
        newStatistics["roundTripTime"] = 0
        newStatistics["primaryAudioBytesSent"] = 0
        newStatistics["primaryAudioPacketSendDelay"] = 0
        newStatistics["primaryAudioPacketsSent"] = 0
        newStatistics["primaryAudioPacketsLost"] = 0
        newStatistics["primaryAudioLevel"] = 0
        newStatistics["primaryAudioSamplesSent"] = 0
        newStatistics["primaryVideoBytesSent"] = 0
        newStatistics["primaryVideoPacketSendDelay"] = 0
        newStatistics["primaryVideoPacketsSent"] = 0
        newStatistics["primaryVideoPacketsLost"] = 0
        newStatistics["primaryVideoWidth"] = 0
        newStatistics["primaryVideoHeight"] = 0
        newStatistics["primaryVideoFramesSent"] = 0
        newStatistics["secondaryAudioBytesSent"] = 0
        newStatistics["secondaryAudioPacketSendDelay"] = 0
        newStatistics["secondaryAudioPacketsSent"] = 0
        newStatistics["secondaryAudioPacketsLost"] = 0
        newStatistics["secondaryAudioLevel"] = 0
        newStatistics["secondaryAudioSamplesSent"] = 0
        newStatistics["secondaryVideoBytesSent"] = 0
        newStatistics["secondaryVideoPacketSendDelay"] = 0
        newStatistics["secondaryVideoPacketsSent"] = 0
        newStatistics["secondaryVideoPacketsLost"] = 0
        newStatistics["secondaryVideoWidth"] = 0
        newStatistics["secondaryVideoHeight"] = 0
        newStatistics["secondaryVideoFramesSent"] = 0
        if (oldStatistics == nil) {
            for transmission in transmissions {
                if (transmission.getAudioConsumer() != nil || transmission.getVideoConsumer() != nil) {
                    let stream = transmission.getAudioConsumer() != nil ? transmission.getAudioConsumer()! : transmission.getVideoConsumer()!
                    stream.updateStatistics(nil, transports, failureTimestamp)
                }
            }
            let currentTimestamp = Int64(Date().timeIntervalSince1970 * 1000)
            newStatistics["timestamp"] = currentTimestamp
            oldStatistics = newStatistics
        } else {
            let PC = pc
            let gettingStatsPromise = Promise<RTCStatisticsReport?>.pending()
            if (!dataChannelOpened) {
                gettingStatsPromise.fulfill(nil)
            } else {
                pc.statistics { report in
                    gettingStatsPromise.fulfill(report)
                }
            }
            gettingStatsPromise.then({ report in
                if (self.pc == PC) {
                    for transmission in self.transmissions {
                        if (transmission.getAudioConsumer() != nil || transmission.getVideoConsumer() != nil) {
                            let stream = transmission.getAudioConsumer() != nil ? transmission.getAudioConsumer()! : transmission.getVideoConsumer()!
                            stream.updateStatistics(report, self.transports, self.failureTimestamp)
                        }
                    }
                    let currentTimestamp = Int64(Date().timeIntervalSince1970 * 1000)
                    newStatistics["timestamp"] = currentTimestamp
                    if (report != nil) {
                        var selectedCandidatePair: RTCStatistics! = nil
                        var localCandidate: RTCStatistics! = nil
                        var remoteCandidate: RTCStatistics! = nil
                        var primaryAudioOutboundRtp: RTCStatistics! = nil
                        var primaryVideoOutboundRtp: RTCStatistics! = nil
                        var primaryAudioRemoteInboundRtp: RTCStatistics! = nil
                        var primaryVideoRemoteInboundRtp: RTCStatistics! = nil
                        var primaryAudioTrack: RTCStatistics! = nil
                        var primaryVideoTrack: RTCStatistics! = nil
                        var primaryAudioSource: RTCStatistics! = nil
                        var primaryVideoSource: RTCStatistics! = nil
                        var secondaryAudioOutboundRtp: RTCStatistics! = nil
                        var secondaryVideoOutboundRtp: RTCStatistics! = nil
                        var secondaryAudioRemoteInboundRtp: RTCStatistics! = nil
                        var secondaryVideoRemoteInboundRtp: RTCStatistics! = nil
                        var secondaryAudioTrack: RTCStatistics! = nil
                        var secondaryVideoTrack: RTCStatistics! = nil
                        var secondaryAudioSource: RTCStatistics! = nil
                        var secondaryVideoSource: RTCStatistics! = nil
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
                                case "audio-track":
                                    if (self.isSendingPrimaryAudio() && self.primaryAudioBuffer.getTrack().trackId == stats.values["trackIdentifier"] as! String) {
                                        primaryAudioTrack = stats
                                    }
                                    if (self.isSendingSecondaryAudio() && self.secondaryAudioBuffer.getTrack().trackId == stats.values["trackIdentifier"] as! String) {
                                        secondaryAudioTrack = stats
                                    }
                                case "video-track":
                                    if (self.isSendingPrimaryVideo() && self.primaryVideoBuffer.getTrack().trackId == stats.values["trackIdentifier"] as! String) {
                                        primaryVideoTrack = stats
                                    }
                                    if (self.isSendingSecondaryVideo() && self.secondaryVideoBuffer.getTrack().trackId == stats.values["trackIdentifier"] as! String) {
                                        secondaryVideoTrack = stats
                                    }
                                case "audio-media-source":
                                    if (self.isSendingPrimaryAudio() && self.primaryAudioBuffer.getTrack().trackId == stats.values["trackIdentifier"] as! String) {
                                        primaryAudioSource = stats
                                    }
                                    if (self.isSendingSecondaryAudio() && self.secondaryAudioBuffer.getTrack().trackId == stats.values["trackIdentifier"] as! String) {
                                        secondaryAudioSource = stats
                                    }
                                case "video-media-source":
                                    if (self.isSendingPrimaryVideo() && self.primaryVideoBuffer.getTrack().trackId == stats.values["trackIdentifier"] as! String) {
                                        primaryVideoSource = stats
                                    }
                                    if (self.isSendingSecondaryVideo() && self.secondaryVideoBuffer.getTrack().trackId == stats.values["trackIdentifier"] as! String) {
                                        secondaryVideoSource = stats
                                    }
                                default:
                                    break
                            }
                        }
                        for stats in report!.statistics.values {
                            switch ("\(stats.values["kind"] as? String ?? "nil")-\(stats.type)") {
                                case "audio-outbound-rtp":
                                    if (self.isSendingPrimaryAudio() && primaryAudioTrack != nil && primaryAudioTrack.id == stats.values["trackId"] as? String) {
                                        primaryAudioOutboundRtp = stats
                                    }
                                    if (self.isSendingSecondaryAudio() && secondaryAudioTrack != nil && secondaryAudioTrack.id == stats.values["trackId"] as? String) {
                                        secondaryAudioOutboundRtp = stats
                                    }
                                case "video-outbound-rtp":
                                    if (self.isSendingPrimaryVideo() && primaryVideoTrack != nil && primaryVideoTrack.id == stats.values["trackId"] as? String && primaryVideoTrack.values["frameWidth"] == stats.values["frameWidth"] && primaryVideoTrack.values["frameHeight"] == stats.values["frameHeight"]) {
                                        primaryVideoOutboundRtp = stats
                                    }
                                    if (self.isSendingSecondaryVideo() && secondaryVideoTrack != nil && secondaryVideoTrack.id == stats.values["trackId"] as? String && secondaryVideoTrack.values["frameWidth"] == stats.values["frameWidth"] && secondaryVideoTrack.values["frameHeight"] == stats.values["frameHeight"]) {
                                        secondaryVideoOutboundRtp = stats
                                    }
                                default:
                                    break
                            }
                        }
                        for stats in report!.statistics.values {
                            switch ("\(stats.values["kind"] as? String ?? "nil")-\(stats.type)") {
                                case "audio-remote-inbound-rtp":
                                    if (self.isSendingPrimaryAudio() && primaryAudioOutboundRtp != nil && primaryAudioOutboundRtp.id == stats.values["localId"] as? String) {
                                        primaryAudioRemoteInboundRtp = stats
                                    }
                                    if (self.isSendingSecondaryAudio() && secondaryAudioOutboundRtp != nil && secondaryAudioOutboundRtp.id == stats.values["localId"] as? String) {
                                        secondaryAudioRemoteInboundRtp = stats
                                    }
                                case "video-remote-inbound-rtp":
                                    if (self.isSendingPrimaryVideo() && primaryVideoOutboundRtp != nil && primaryVideoOutboundRtp.id == stats.values["localId"] as? String) {
                                        primaryVideoRemoteInboundRtp = stats
                                    }
                                    if (self.isSendingSecondaryVideo() && secondaryVideoOutboundRtp != nil && secondaryVideoOutboundRtp.id == stats.values["localId"] as? String) {
                                        secondaryVideoRemoteInboundRtp = stats
                                    }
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
                        if (primaryAudioOutboundRtp != nil) {
                            newStatistics["primaryAudioBytesSent"] = (primaryAudioOutboundRtp.values["bytesSent"] as! Int64)
                            newStatistics["primaryAudioPacketSendDelay"] = 0 // TODO: Replace with `totalPacketSendDelay` when it is added
                            newStatistics["primaryAudioPacketsSent"] = (primaryAudioOutboundRtp.values["packetsSent"] as! Int64)
                        }
                        if (secondaryAudioOutboundRtp != nil) {
                            newStatistics["secondaryAudioBytesSent"] = (secondaryAudioOutboundRtp.values["bytesSent"] as! Int64)
                            newStatistics["secondaryAudioPacketSendDelay"] = 0 // TODO: Replace with `totalPacketSendDelay` when it is added
                            newStatistics["secondaryAudioPacketsSent"] = (secondaryAudioOutboundRtp.values["packetsSent"] as! Int64)
                        }
                        if (primaryAudioRemoteInboundRtp != nil) {
                            newStatistics["primaryAudioPacketsLost"] = (primaryAudioRemoteInboundRtp.values["packetsLost"] as! Int64)
                        }
                        if (secondaryAudioRemoteInboundRtp != nil) {
                            newStatistics["secondaryAudioPacketsLost"] = (secondaryAudioRemoteInboundRtp.values["packetsLost"] as! Int64)
                        }
                        if (primaryAudioSource != nil) {
                            if (primaryAudioSource.values["audioLevel"] != nil) { // FIXME: During recovery `audioSource` might have no `audioLevel` property
                                newStatistics["primaryAudioLevel"] = Int64(primaryAudioSource.values["audioLevel"] as! Double * 100)
                            }
                            if (primaryAudioSource.values["totalSamplesDuration"] != nil) { // FIXME: During recovery `audioSource` might have no `totalSamplesDuration` property
                                newStatistics["primaryAudioSamplesSent"] = Int64(primaryAudioSource.values["totalSamplesDuration"] as! Double * 48000)
                            }
                        }
                        if (secondaryAudioSource != nil) {
                            if (secondaryAudioSource.values["audioLevel"] != nil) { // FIXME: During recovery `audioSource` might have no `audioLevel` property
                                newStatistics["secondaryAudioLevel"] = Int64(secondaryAudioSource.values["audioLevel"] as! Double * 100)
                            }
                            if (secondaryAudioSource.values["totalSamplesDuration"] != nil) { // FIXME: During recovery `audioSource` might have no `totalSamplesDuration` property
                                newStatistics["secondaryAudioSamplesSent"] = Int64(secondaryAudioSource.values["totalSamplesDuration"] as! Double * 48000)
                            }
                        }
                        if (primaryVideoOutboundRtp != nil) {
                            newStatistics["primaryVideoBytesSent"] = (primaryVideoOutboundRtp.values["bytesSent"] as! Int64)
                            newStatistics["primaryVideoPacketSendDelay"] = Int64(primaryVideoOutboundRtp.values["totalPacketSendDelay"] as! Double * 1000)
                            newStatistics["primaryVideoPacketsSent"] = (primaryVideoOutboundRtp.values["packetsSent"] as! Int64)
                        }
                        if (secondaryVideoOutboundRtp != nil) {
                            newStatistics["secondaryVideoBytesSent"] = (secondaryVideoOutboundRtp.values["bytesSent"] as! Int64)
                            newStatistics["secondaryVideoPacketSendDelay"] = Int64(secondaryVideoOutboundRtp.values["totalPacketSendDelay"] as! Double * 1000)
                            newStatistics["secondaryVideoPacketsSent"] = (secondaryVideoOutboundRtp.values["packetsSent"] as! Int64)
                        }
                        if (primaryVideoRemoteInboundRtp != nil) {
                            newStatistics["primaryVideoPacketsLost"] = (primaryVideoRemoteInboundRtp.values["packetsLost"] as! Int64)
                        }
                        if (secondaryVideoRemoteInboundRtp != nil) {
                            newStatistics["secondaryVideoPacketsLost"] = (secondaryVideoRemoteInboundRtp.values["packetsLost"] as! Int64)
                        }
                        if (primaryVideoTrack != nil) {
                            if (primaryVideoTrack.values["frameWidth"] != nil) {
                                newStatistics["primaryVideoWidth"] = (primaryVideoTrack.values["frameWidth"] as! Int64)
                            }
                            if (primaryVideoTrack.values["frameHeight"] != nil) {
                                newStatistics["primaryVideoHeight"] = (primaryVideoTrack.values["frameHeight"] as! Int64)
                            }
                            newStatistics["primaryVideoFramesSent"] = (primaryVideoTrack.values["framesSent"] as! Int64)
                        }
                        if (secondaryVideoTrack != nil) {
                            if (secondaryVideoTrack.values["frameWidth"] != nil) {
                                newStatistics["secondaryVideoWidth"] = (secondaryVideoTrack.values["frameWidth"] as! Int64)
                            }
                            if (secondaryVideoTrack.values["frameHeight"] != nil) {
                                newStatistics["secondaryVideoHeight"] = (secondaryVideoTrack.values["frameHeight"] as! Int64)
                            }
                            newStatistics["secondaryVideoFramesSent"] = (secondaryVideoTrack.values["framesSent"] as! Int64)
                        }
                    }
                    let dT = Double(newStatistics["timestamp"]! - self.oldStatistics["timestamp"]!) / 1000.0
                    var primaryAudioStatistics = MediaStreamAudioStatistics(0, 0, 0, 0, 0, 0, self.primaryAudioTotalDuration, self.primaryAudioTotalRecoveryDuration, self.primaryAudioTotalSilenceDuration, self.transports)
                    var primaryVideoStatistics = MediaStreamVideoStatistics(0, 0, 0, 0, 0, 0, 0, self.primaryVideoTotalDuration, self.primaryVideoTotalRecoveryDuration, self.primaryVideoTotalFreezesDuration, self.transports)
                    var secondaryAudioStatistics = MediaStreamAudioStatistics(0, 0, 0, 0, 0, 0, self.secondaryAudioTotalDuration, self.secondaryAudioTotalRecoveryDuration, self.secondaryAudioTotalSilenceDuration, self.transports)
                    var secondaryVideoStatistics = MediaStreamVideoStatistics(0, 0, 0, 0, 0, 0, 0, self.secondaryVideoTotalDuration, self.secondaryVideoTotalRecoveryDuration, self.secondaryVideoTotalFreezesDuration, self.transports)
                    if (self.isSendingPrimaryAudio()) {
                        self.primaryAudioTotalDuration += currentTimestamp - self.oldStatistics["timestamp"]!
                        if (self.failureTimestamp != nil) {
                            self.primaryAudioTotalRecoveryDuration += currentTimestamp - max(self.failureTimestamp, self.oldStatistics["timestamp"]!)
                        }
                        primaryAudioStatistics = MediaStreamAudioStatistics(Int32(newStatistics["roundTripTime"]!),
                                                                            Double(newStatistics["primaryAudioBytesSent"]! - self.oldStatistics["primaryAudioBytesSent"]!) * 8.0 / dT,
                                                                            Double(newStatistics["primaryAudioPacketSendDelay"]! - self.oldStatistics["primaryAudioPacketSendDelay"]!) * 1.0 / Double(newStatistics["primaryAudioPacketsSent"]! - self.oldStatistics["primaryAudioPacketsSent"]!),
                                                                            Double(newStatistics["primaryAudioPacketsLost"]! - self.oldStatistics["primaryAudioPacketsLost"]!) * 100.0 / Double(newStatistics["primaryAudioPacketsSent"]! - self.oldStatistics["primaryAudioPacketsSent"]! + newStatistics["primaryAudioPacketsLost"]! - self.oldStatistics["primaryAudioPacketsLost"]!),
                                                                            Int32(newStatistics["primaryAudioLevel"]!),
                                                                            Double(newStatistics["primaryAudioSamplesSent"]! - self.oldStatistics["primaryAudioSamplesSent"]!) / dT,
                                                                            self.primaryAudioTotalDuration,
                                                                            self.primaryAudioTotalRecoveryDuration,
                                                                            self.primaryAudioTotalSilenceDuration,
                                                                            self.transports)
                    }
                    if (self.isSendingPrimaryVideo()) {
                        self.primaryVideoTotalDuration += currentTimestamp - self.oldStatistics["timestamp"]!
                        if (self.failureTimestamp != nil) {
                            self.primaryVideoTotalRecoveryDuration += currentTimestamp - max(self.failureTimestamp, self.oldStatistics["timestamp"]!)
                        }
                        primaryVideoStatistics = MediaStreamVideoStatistics(Int32(newStatistics["roundTripTime"]!),
                                                                            Double(newStatistics["primaryVideoBytesSent"]! - self.oldStatistics["primaryVideoBytesSent"]!) * 8.0 / dT,
                                                                            Double(newStatistics["primaryVideoPacketSendDelay"]! - self.oldStatistics["primaryVideoPacketSendDelay"]!) * 1.0 / Double(newStatistics["primaryVideoPacketsSent"]! - self.oldStatistics["primaryVideoPacketsSent"]!),
                                                                            Double(newStatistics["primaryVideoPacketsLost"]! - self.oldStatistics["primaryVideoPacketsLost"]!) * 100.0 / Double(newStatistics["primaryVideoPacketsSent"]! - self.oldStatistics["primaryVideoPacketsSent"]! + newStatistics["primaryVideoPacketsLost"]! - self.oldStatistics["primaryVideoPacketsLost"]!),
                                                                            Int32(newStatistics["primaryVideoWidth"]!),
                                                                            Int32(newStatistics["primaryVideoHeight"]!),
                                                                            Double(newStatistics["primaryVideoFramesSent"]! - self.oldStatistics["primaryVideoFramesSent"]!) / dT,
                                                                            self.primaryVideoTotalDuration,
                                                                            self.primaryVideoTotalRecoveryDuration,
                                                                            self.primaryVideoTotalFreezesDuration,
                                                                            self.transports)
                    }
                    if (self.isSendingSecondaryAudio()) {
                        self.secondaryAudioTotalDuration += currentTimestamp - self.oldStatistics["timestamp"]!
                        if (self.failureTimestamp != nil) {
                            self.secondaryAudioTotalRecoveryDuration += currentTimestamp - max(self.failureTimestamp, self.oldStatistics["timestamp"]!)
                        }
                        secondaryAudioStatistics = MediaStreamAudioStatistics(Int32(newStatistics["roundTripTime"]!),
                                                                              Double(newStatistics["secondaryAudioBytesSent"]! - self.oldStatistics["secondaryAudioBytesSent"]!) * 8.0 / dT,
                                                                              Double(newStatistics["secondaryAudioPacketSendDelay"]! - self.oldStatistics["secondaryAudioPacketSendDelay"]!) * 1.0 / Double(newStatistics["secondaryAudioPacketsSent"]! - self.oldStatistics["secondaryAudioPacketsSent"]!),
                                                                              Double(newStatistics["secondaryAudioPacketsLost"]! - self.oldStatistics["secondaryAudioPacketsLost"]!) * 100.0 / Double(newStatistics["secondaryAudioPacketsSent"]! - self.oldStatistics["secondaryAudioPacketsSent"]! + newStatistics["secondaryAudioPacketsLost"]! - self.oldStatistics["secondaryAudioPacketsLost"]!),
                                                                              Int32(newStatistics["secondaryAudioLevel"]!),
                                                                              Double(newStatistics["secondaryAudioSamplesSent"]! - self.oldStatistics["secondaryAudioSamplesSent"]!) / dT,
                                                                              self.secondaryAudioTotalDuration,
                                                                              self.secondaryAudioTotalRecoveryDuration,
                                                                              self.secondaryAudioTotalSilenceDuration,
                                                                              self.transports)
                    }
                    if (self.isSendingSecondaryVideo()) {
                        self.secondaryVideoTotalDuration += currentTimestamp - self.oldStatistics["timestamp"]!
                        if (self.failureTimestamp != nil) {
                            self.secondaryVideoTotalRecoveryDuration += currentTimestamp - max(self.failureTimestamp, self.oldStatistics["timestamp"]!)
                        }
                        secondaryVideoStatistics = MediaStreamVideoStatistics(Int32(newStatistics["roundTripTime"]!),
                                                                              Double(newStatistics["secondaryVideoBytesSent"]! - self.oldStatistics["secondaryVideoBytesSent"]!) * 8.0 / dT,
                                                                              Double(newStatistics["secondaryVideoPacketSendDelay"]! - self.oldStatistics["secondaryVideoPacketSendDelay"]!) * 1.0 / Double(newStatistics["secondaryVideoPacketsSent"]! - self.oldStatistics["secondaryVideoPacketsSent"]!),
                                                                              Double(newStatistics["secondaryVideoPacketsLost"]! - self.oldStatistics["secondaryVideoPacketsLost"]!) * 100.0 / Double(newStatistics["secondaryVideoPacketsSent"]! - self.oldStatistics["secondaryVideoPacketsSent"]! + newStatistics["secondaryVideoPacketsLost"]! - self.oldStatistics["secondaryVideoPacketsLost"]!),
                                                                              Int32(newStatistics["secondaryVideoWidth"]!),
                                                                              Int32(newStatistics["secondaryVideoHeight"]!),
                                                                              Double(newStatistics["secondaryVideoFramesSent"]! - self.oldStatistics["secondaryVideoFramesSent"]!) / dT,
                                                                              self.secondaryVideoTotalDuration,
                                                                              self.secondaryVideoTotalRecoveryDuration,
                                                                              self.secondaryVideoTotalFreezesDuration,
                                                                              self.transports)
                    }
                    if (self.primaryStream != nil) {
                        self.primaryStream.onAudioStatistics(primaryAudioStatistics)
                        self.primaryStream.onVideoStatistics(primaryVideoStatistics)
                    }
                    if (self.secondaryStream != nil) {
                        self.secondaryStream.onAudioStatistics(secondaryAudioStatistics)
                        self.secondaryStream.onVideoStatistics(secondaryVideoStatistics)
                    }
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

    private func createDataChannelInit() -> RTCDataChannelConfiguration {
        let configuration = RTCDataChannelConfiguration()
        configuration.isOrdered = true
        configuration.isNegotiated = true
        configuration.channelId = 1
        return configuration
    }

    private func configureAudioTransceiver(_ audioTransceiver: RTCRtpTransceiver, _ audioBuffer: MediaStreamAudioBuffer, _ stream: MediaStream) {}

    private func configureVideoTransceiver(_ videoTransceiver: RTCRtpTransceiver, _ videoBuffer: MediaStreamVideoBuffer, _ stream: MediaStream) {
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
        primaryVideoTransceiver.sender.parameters = parameters
    }

    private func fixLocalSdp(_ localSdp: String) -> String {
        var localSdpSections = localSdp.replacingOccurrences(of: "\r\na=candidate:.*", with: "", options: .regularExpression)
                                       .replacingOccurrences(of: "\r\nm=", with: "\r\n\0m=").components(separatedBy: "\0")
        if (dataChannelOpened) {
            for i in 2..<min(6, localSdpSections.count) {
                localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=msid:.*", with: "", options: .regularExpression)
                if (i == 2) {
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=mid:.*", with: "$0\r\na=label:me:primary", options: .regularExpression)
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=mid:.*", with: "$0\r\na=msid:me#primary \(primaryAudioTransceiver.sender.track != nil ? primaryAudioTransceiver.sender.track!.trackId.lowercased() : "-")", options: .regularExpression)
                }
                if (i == 3) {
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=mid:.*", with: "$0\r\na=label:me:primary", options: .regularExpression)
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=mid:.*", with: "$0\r\na=msid:me#primary \(primaryVideoTransceiver.sender.track != nil ? primaryVideoTransceiver.sender.track!.trackId.lowercased() : "-")", options: .regularExpression)
                }
                if (i == 4) {
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=mid:.*", with: "$0\r\na=label:me:secondary", options: .regularExpression)
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=mid:.*", with: "$0\r\na=msid:me#secondary \(secondaryAudioTransceiver.sender.track != nil ? secondaryAudioTransceiver.sender.track!.trackId.lowercased() : "-")", options: .regularExpression)
                }
                if (i == 5) {
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=mid:.*", with: "$0\r\na=label:me:secondary", options: .regularExpression)
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=mid:.*", with: "$0\r\na=msid:me#secondary \(secondaryVideoTransceiver.sender.track != nil ? secondaryVideoTransceiver.sender.track!.trackId.lowercased() : "-")", options: .regularExpression)
                }
                if (localSdpSections[i].starts(with: "m=video")) {
                    // FIXME: Mind API doesn't support switching simulcast on/off on the fly, but WebRTC library doesn't
                    // add simulcast attributes to video sections which are initialized in `inactive` state, that's why we
                    // have to add all necessary simulcast attributes to the offer SDP, if they are missing.
                    if (!localSdpSections[i].contains("\r\na=simulcast")) {
                        localSdpSections[i] = localSdpSections[i] + "a=rid:h send\r\na=rid:m send\r\na=rid:l send\r\na=simulcast:send h;~m;~l\r\n"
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
            for i in  6..<localSdpSections.count {
                localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=msid:.*", with: "", options: .regularExpression)
                localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=mid:.*", with: "$0\r\na=msid:- -", options: .regularExpression)
                let transmission = transmissions[(i - 6) / 2]
                if (transmission.getAudioConsumer() != nil && localSdpSections[i].starts(with: "m=audio")) {
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=mid:.*", with: "$0\r\na=label:\(transmission.getAudioConsumer().getLabel())", options: .regularExpression)
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=msid:.*", with: "\r\na=msid:\(transmission.getAudioConsumer().getLabel().replacingOccurrences(of: ":", with: "#")) \(transmission.getAudioTransceiver().receiver.track!.trackId)", options: .regularExpression)
                }
                if (transmission.getVideoConsumer() != nil && localSdpSections[i].starts(with: "m=video")) {
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=mid:.*", with: "$0\r\na=label:\(transmission.getVideoConsumer().getLabel())", options: .regularExpression)
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=msid:.*", with: "\r\na=msid:\(transmission.getVideoConsumer().getLabel().replacingOccurrences(of: ":", with: "#")) \(transmission.getVideoTransceiver().receiver.track!.trackId)", options: .regularExpression);
                    // FIXME: Since WebRTC provides no API for choosing maximum bitrate of the receiving video, we have to
                    // munge the offer SDP and add `b=TIAS` attribute for video section manually to set the maximum bitrate
                    // of the video which we are going to receive.
                    if (transmission.getVideoConsumer().getMaxVideoBitrate() < Int32.max) {
                        localSdpSections[i] = localSdpSections[i] + "b=TIAS:\(transmission.getVideoConsumer().getMaxVideoBitrate())\r\n"
                    }
                }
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
                // have to remove all simulcast attributes from the answer SDP, if they were added to the offer SDP.
                if (!localSdpSections[i].contains("\r\na=simulcast")) {
                    remoteSdpSections[i] = remoteSdpSections[i].replacingOccurrences(of: "\r\na=(rid:[hml]|simulcast).*", with: "", options: .regularExpression)
                }
                // FIXME: Any attempt to set remote SDP which contains `b=TIAS` line(s) in any `m=video` section (even
                // if it corresponds to receiving or video) forces WebRTC library to pause (for a while) medium & high
                // simulcast substreams of all videos which we are sending.
                remoteSdpSections[i] = remoteSdpSections[i].replacingOccurrences(of: "\r\nb=TIAS:.*", with: "", options: .regularExpression)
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

    private func enableRedForOpus(_ localSdp: String) -> String {
        // FIXME: WebRTC library doesn't activate RED for Opus by default, so we have to activate it explicitly, but
        // since `setCodecPreferences` API isn't available in WebRTC library for iOS, we have to munge the offer SDP
        // and change the order of codecs for all `a=audio` sections such that RED payload appears before Opus payload
        // in SDP. The code is that dump stupid because we know that there only two codecs (RED and Opus) are enabled
        // for transmitting audio in our WebRTC library and WebRTC library uses static payloads for them (`111` for
        // Opus and `63` for RED).
        return localSdp.replacingOccurrences(of: "\r\nm=audio 9 UDP/TLS/RTP/SAVPF 111 63\r\n", with: "\r\nm=audio 9 UDP/TLS/RTP/SAVPF 63 111\r\n")
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }

    static func == (lhs: WebRtcConnection, rhs: WebRtcConnection) -> Bool {
        return lhs === rhs
    }

}
