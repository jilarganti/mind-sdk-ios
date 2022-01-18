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
    private var primaryPublication: WebRtcPublication
    private var secondaryPublication: WebRtcPublication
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

    private var subscriptions: [WebRtcSubscription]

    init(_ session: ConferenceSession) {
        self.session = session
        self.primaryPublication = WebRtcPublication()
        self.secondaryPublication = WebRtcPublication()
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
        self.subscriptions = []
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
                for subscription in subscriptions {
                    if (subscription.getAudioConsumer() != nil || subscription.getVideoConsumer() != nil) {
                        let stream = subscription.getAudioConsumer() != nil ? subscription.getAudioConsumer()! : subscription.getVideoConsumer()!
                        stream.resetStatistics()
                    }
                }
                oldStatistics = nil
                updateStatistics()
                statisticsUpdatingWorkItem = session.scheduleOnMainThreadWithFixedDelay({ self.updateStatistics() }, 1000)
            }
        }
        if (dataChannelOpened) {
            if (primaryPublication.getAudioTransceiver() == nil) {
                primaryPublication.setAudioTransceiver(pc.addTransceiver(of: .audio, init: createAudioTransceiverInit()))
            }
            if (primaryPublication.getVideoTransceiver() == nil) {
                primaryPublication.setVideoTransceiver(pc.addTransceiver(of: .video, init: createVideoTransceiverInit()))
            }
            if (secondaryPublication.getAudioTransceiver() == nil) {
                secondaryPublication.setAudioTransceiver(pc.addTransceiver(of: .audio, init: createAudioTransceiverInit()))
            }
            if (secondaryPublication.getVideoTransceiver() == nil) {
                secondaryPublication.setVideoTransceiver(pc.addTransceiver(of: .video, init: createVideoTransceiverInit()))
            }
            if (isSendingPrimaryAudio()) {
                primaryPublication.getAudioTransceiver().setDirection(.sendOnly, error: nil)
                primaryPublication.getAudioTransceiver().sender.track = primaryPublication.getAudioBuffer().getTrack()
                configureAudioTransceiver(primaryPublication.getAudioTransceiver(), primaryPublication.getAudioBuffer(), primaryPublication.getStream())
            } else {
                primaryPublication.getAudioTransceiver().setDirection(.inactive, error: nil)
                primaryPublication.getAudioTransceiver().sender.track = nil
            }
            if (isSendingPrimaryVideo()) {
                primaryPublication.getVideoTransceiver().setDirection(.sendOnly, error: nil)
                primaryPublication.getVideoTransceiver().sender.track = primaryPublication.getVideoBuffer().getTrack()
                configureVideoTransceiver(primaryPublication.getVideoTransceiver(), primaryPublication.getVideoBuffer(), primaryPublication.getStream())
            } else {
                primaryPublication.getVideoTransceiver().setDirection(.inactive, error: nil)
                primaryPublication.getVideoTransceiver().sender.track = nil
            }
            if (isSendingSecondaryAudio()) {
                secondaryPublication.getAudioTransceiver().setDirection(.sendOnly, error: nil)
                secondaryPublication.getAudioTransceiver().sender.track = secondaryPublication.getAudioBuffer().getTrack()
                configureAudioTransceiver(secondaryPublication.getAudioTransceiver(), secondaryPublication.getAudioBuffer(), secondaryPublication.getStream())
            } else {
                secondaryPublication.getAudioTransceiver().setDirection(.inactive, error: nil)
                secondaryPublication.getAudioTransceiver().sender.track = nil
            }
            if (isSendingSecondaryVideo()) {
                secondaryPublication.getVideoTransceiver().setDirection(.sendOnly, error: nil)
                secondaryPublication.getVideoTransceiver().sender.track = secondaryPublication.getVideoBuffer().getTrack()
                configureVideoTransceiver(secondaryPublication.getVideoTransceiver(), secondaryPublication.getVideoBuffer(), secondaryPublication.getStream())
            } else {
                secondaryPublication.getVideoTransceiver().setDirection(.inactive, error: nil)
                secondaryPublication.getVideoTransceiver().sender.track = nil
            }
            let inactive = RTCRtpTransceiverInit()
            inactive.direction = .inactive
            for subscription in subscriptions {
                if (subscription.getAudioTransceiver() == nil) {
                    subscription.setAudioTransceiver(pc.addTransceiver(of: .audio, init: inactive))
                }
                if (subscription.getVideoTransceiver() == nil) {
                    subscription.setVideoTransceiver(pc.addTransceiver(of: .video, init: inactive))
                }
                if (subscription.getAudioConsumer() != nil) {
                    if (subscription.getAudioTransceiver().direction != .recvOnly) {
                        subscription.getAudioTransceiver().setDirection(.recvOnly, error: nil)
                        subscription.getAudioConsumer().onAudioBuffer(MediaStreamAudioBuffer(subscription.getAudioTransceiver().receiver.track as! RTCAudioTrack, true))
                    }
                } else {
                    subscription.getAudioTransceiver().setDirection(.inactive, error: nil)
                }
                if (subscription.getVideoConsumer() != nil) {
                    if (subscription.getVideoTransceiver().direction != .recvOnly) {
                        subscription.getVideoTransceiver().setDirection(.recvOnly, error: nil)
                        subscription.getVideoConsumer().onVideoBuffer(MediaStreamVideoBuffer(subscription.getVideoTransceiver().receiver.track as! RTCVideoTrack, true, Int.max, 1, 1.0))
                    }
                } else {
                    subscription.getVideoTransceiver().setDirection(.inactive, error: nil)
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
        primaryPublication.setAudioBuffer(nil)
        primaryPublication.setVideoBuffer(nil)
        if (primaryPublication.getStream() != nil) {
            primaryPublication.getStream().removeAudioConsumer(self)
            primaryPublication.getStream().removeVideoConsumer(self)
            primaryPublication.setStream(nil)
        }
        secondaryPublication.setAudioBuffer(nil)
        secondaryPublication.setVideoBuffer(nil)
        if (secondaryPublication.getStream() != nil) {
            secondaryPublication.getStream().removeAudioConsumer(self)
            secondaryPublication.getStream().removeVideoConsumer(self)
            secondaryPublication.setStream(nil)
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
        return primaryPublication.getStream()
    }

    func setPrimaryMediaStream(_ primaryStream: MediaStream!) {
        if (destroyed) {
            preconditionFailure("WebRTC connection has been already destroyed")
        }
        if (primaryPublication.getStream() !== primaryStream) {
            if (primaryPublication.getStream() != nil) {
                primaryPublication.getStream().removeAudioConsumer(self)
                primaryPublication.getStream().removeVideoConsumer(self)
            }
            primaryPublication.setStream(primaryStream)
            if (primaryStream != nil) {
                primaryStream.addAudioConsumer(self, 1.0)
                primaryStream.addVideoConsumer(self)
            }
        }
    }

    func isSendingPrimaryAudio() -> Bool {
        return primaryPublication.getAudioBuffer() != nil
    }

    func isSendingPrimaryVideo() -> Bool {
        return primaryPublication.getVideoBuffer() != nil
    }

    func getSecondaryMediaStream() -> MediaStream! {
        return secondaryPublication.getStream()
    }

    func setSecondaryMediaStream(_ secondaryStream: MediaStream!) {
        if (destroyed) {
            preconditionFailure("WebRTC connection has been already destroyed")
        }
        if (secondaryPublication.getStream() !== secondaryStream) {
            if (secondaryPublication.getStream() != nil) {
                secondaryPublication.getStream().removeAudioConsumer(self)
                secondaryPublication.getStream().removeVideoConsumer(self)
            }
            secondaryPublication.setStream(secondaryStream)
            if (secondaryStream != nil) {
                secondaryStream.addAudioConsumer(self, 1.0)
                secondaryStream.addVideoConsumer(self)
            }
        }
    }

    func isSendingSecondaryAudio() -> Bool {
        return secondaryPublication.getAudioBuffer() != nil
    }

    func isSendingSecondaryVideo() -> Bool {
        return secondaryPublication.getVideoBuffer() != nil
    }

    func onAudioBuffer(_ audioBuffer: MediaStreamAudioBuffer!, _ supplier: MediaStream) {
        if (!destroyed) {
            if (supplier === primaryPublication.getStream()) {
                if (primaryPublication.getAudioBuffer() !== audioBuffer) {
                    primaryPublication.setAudioBuffer(audioBuffer)
                    open()
                }
            }
            if (supplier === secondaryPublication.getStream()) {
                if (secondaryPublication.getAudioBuffer() !== audioBuffer) {
                    secondaryPublication.setAudioBuffer(audioBuffer)
                    open()
                }
            }
        }
    }

    func onVideoBuffer(_ videoBuffer: MediaStreamVideoBuffer!, _ supplier: MediaStream) {
        if (!destroyed) {
            if (supplier === primaryPublication.getStream()) {
                if (primaryPublication.getVideoBuffer() !== videoBuffer) {
                    primaryPublication.setVideoBuffer(videoBuffer)
                    open()
                }
            }
            if (supplier === secondaryPublication.getStream()) {
                if (secondaryPublication.getVideoBuffer() !== videoBuffer) {
                    secondaryPublication.setVideoBuffer(videoBuffer)
                    open()
                }
            }
        }
    }

    func addAudioConsumer(_ consumer: MediaStream) {
        if (!destroyed) {
            let subscription = getSubscription(consumer)
            subscription.setAudioConsumer(consumer)
            open()
        }
    }

    func removeAudioConsumer(_ consumer: MediaStream) {
        if (!destroyed) {
            let subscription = getSubscription(consumer)
            subscription.setAudioConsumer(nil)
            consumer.onAudioBuffer(nil)
            open()
        }
    }

    func addVideoConsumer(_ consumer: MediaStream) {
        if (!destroyed) {
            let subscription = getSubscription(consumer)
            // The same video consumer can be passed into this method multiple times only if its "max video bitrate"
            // have changed, and in such situation we have to trigger "SDP renegotiation" on our own (i.e. manually).
            if (subscription.getVideoConsumer() == consumer && pc != nil) {
                pc.onRenegotiationNeeded()
            }
            subscription.setVideoConsumer(consumer)
            open()
        }
    }

    func removeVideoConsumer(_ consumer: MediaStream) {
        if (!destroyed) {
            let subscription = getSubscription(consumer)
            subscription.setVideoConsumer(nil)
            consumer.onVideoBuffer(nil)
            open()
        }
    }

    private func getSubscription(_ stream: MediaStream!) -> WebRtcSubscription {
        for subscription in subscriptions {
            if (subscription.getAudioConsumer() === stream || subscription.getVideoConsumer() === stream) {
                return subscription
            }
        }
        for subscription in subscriptions {
            if (subscription.getAudioConsumer() == nil && subscription.getVideoConsumer() == nil) {
                return subscription
            }
        }
        let subscription = WebRtcSubscription()
        subscriptions.append(subscription)
        return subscription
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
            primaryPublication.setAudioTransceiver(nil)
            primaryPublication.setVideoTransceiver(nil)
            secondaryPublication.setAudioTransceiver(nil)
            secondaryPublication.setVideoTransceiver(nil)
            for subscription in subscriptions {
                if (subscription.getAudioConsumer() != nil) {
                    subscription.getAudioConsumer().onAudioBuffer(nil)
                }
                if (subscription.getVideoConsumer() != nil) {
                    subscription.getVideoConsumer().onVideoBuffer(nil)
                }
                subscription.setAudioTransceiver(nil)
                subscription.setVideoTransceiver(nil)
            }

        }
        if (httpPost != nil) {
            httpPost.cancel()
            httpPost = nil
        }
        if (oldStatistics != nil) {
            for subscription in subscriptions {
                if (subscription.getAudioConsumer() != nil || subscription.getVideoConsumer() != nil) {
                    let stream = subscription.getAudioConsumer() != nil ? subscription.getAudioConsumer()! : subscription.getVideoConsumer()!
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
            for subscription in subscriptions {
                if (subscription.getAudioConsumer() != nil || subscription.getVideoConsumer() != nil) {
                    let stream = subscription.getAudioConsumer() != nil ? subscription.getAudioConsumer()! : subscription.getVideoConsumer()!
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
                    for subscription in self.subscriptions {
                        if (subscription.getAudioConsumer() != nil || subscription.getVideoConsumer() != nil) {
                            let stream = subscription.getAudioConsumer() != nil ? subscription.getAudioConsumer()! : subscription.getVideoConsumer()!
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
                                    if (self.isSendingPrimaryAudio() && self.primaryPublication.getAudioBuffer().getTrack().trackId == stats.values["trackIdentifier"] as! String) {
                                        primaryAudioTrack = stats
                                    }
                                    if (self.isSendingSecondaryAudio() && self.secondaryPublication.getAudioBuffer().getTrack().trackId == stats.values["trackIdentifier"] as! String) {
                                        secondaryAudioTrack = stats
                                    }
                                case "video-track":
                                    if (self.isSendingPrimaryVideo() && self.primaryPublication.getVideoBuffer().getTrack().trackId == stats.values["trackIdentifier"] as! String) {
                                        primaryVideoTrack = stats
                                    }
                                    if (self.isSendingSecondaryVideo() && self.secondaryPublication.getVideoBuffer().getTrack().trackId == stats.values["trackIdentifier"] as! String) {
                                        secondaryVideoTrack = stats
                                    }
                                case "audio-media-source":
                                    if (self.isSendingPrimaryAudio() && self.primaryPublication.getAudioBuffer().getTrack().trackId == stats.values["trackIdentifier"] as! String) {
                                        primaryAudioSource = stats
                                    }
                                    if (self.isSendingSecondaryAudio() && self.secondaryPublication.getAudioBuffer().getTrack().trackId == stats.values["trackIdentifier"] as! String) {
                                        secondaryAudioSource = stats
                                    }
                                case "video-media-source":
                                    if (self.isSendingPrimaryVideo() && self.primaryPublication.getVideoBuffer().getTrack().trackId == stats.values["trackIdentifier"] as! String) {
                                        primaryVideoSource = stats
                                    }
                                    if (self.isSendingSecondaryVideo() && self.secondaryPublication.getVideoBuffer().getTrack().trackId == stats.values["trackIdentifier"] as! String) {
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
                    if (self.primaryPublication.getStream() != nil) {
                        self.primaryPublication.getStream().onAudioStatistics(primaryAudioStatistics)
                        self.primaryPublication.getStream().onVideoStatistics(primaryVideoStatistics)
                    }
                    if (self.secondaryPublication.getStream() != nil) {
                        self.secondaryPublication.getStream().onAudioStatistics(secondaryAudioStatistics)
                        self.secondaryPublication.getStream().onVideoStatistics(secondaryVideoStatistics)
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
        primaryPublication.getVideoTransceiver().sender.parameters = parameters
    }

    private func fixLocalSdp(_ localSdp: String) -> String {
        var localSdpSections = localSdp.replacingOccurrences(of: "\r\na=candidate:.*", with: "", options: .regularExpression)
                                       .replacingOccurrences(of: "\r\nm=", with: "\r\n\0m=").components(separatedBy: "\0")
        if (dataChannelOpened) {
            for i in 2..<min(6, localSdpSections.count) {
                localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=msid:.*", with: "", options: .regularExpression)
                if (i == 2) {
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=mid:.*", with: "$0\r\na=label:me:primary", options: .regularExpression)
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=mid:.*", with: "$0\r\na=msid:me#primary \(primaryPublication.getAudioTransceiver().sender.track != nil ? primaryPublication.getAudioTransceiver().sender.track!.trackId.lowercased() : "-")", options: .regularExpression)
                }
                if (i == 3) {
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=mid:.*", with: "$0\r\na=label:me:primary", options: .regularExpression)
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=mid:.*", with: "$0\r\na=msid:me#primary \(primaryPublication.getVideoTransceiver().sender.track != nil ? primaryPublication.getVideoTransceiver().sender.track!.trackId.lowercased() : "-")", options: .regularExpression)
                }
                if (i == 4) {
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=mid:.*", with: "$0\r\na=label:me:secondary", options: .regularExpression)
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=mid:.*", with: "$0\r\na=msid:me#secondary \(secondaryPublication.getAudioTransceiver().sender.track != nil ? secondaryPublication.getAudioTransceiver().sender.track!.trackId.lowercased() : "-")", options: .regularExpression)
                }
                if (i == 5) {
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=mid:.*", with: "$0\r\na=label:me:secondary", options: .regularExpression)
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=mid:.*", with: "$0\r\na=msid:me#secondary \(secondaryPublication.getVideoTransceiver().sender.track != nil ? secondaryPublication.getVideoTransceiver().sender.track!.trackId.lowercased() : "-")", options: .regularExpression)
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
                let subscription = subscriptions[(i - 6) / 2]
                if (subscription.getAudioConsumer() != nil && localSdpSections[i].starts(with: "m=audio")) {
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=mid:.*", with: "$0\r\na=label:\(subscription.getAudioConsumer().getLabel())", options: .regularExpression)
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=msid:.*", with: "\r\na=msid:\(subscription.getAudioConsumer().getLabel().replacingOccurrences(of: ":", with: "#")) \(subscription.getAudioTransceiver().receiver.track!.trackId)", options: .regularExpression)
                }
                if (subscription.getVideoConsumer() != nil && localSdpSections[i].starts(with: "m=video")) {
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=mid:.*", with: "$0\r\na=label:\(subscription.getVideoConsumer().getLabel())", options: .regularExpression)
                    localSdpSections[i] = localSdpSections[i].replacingOccurrences(of: "\r\na=msid:.*", with: "\r\na=msid:\(subscription.getVideoConsumer().getLabel().replacingOccurrences(of: ":", with: "#")) \(subscription.getVideoTransceiver().receiver.track!.trackId)", options: .regularExpression);
                    // FIXME: Since WebRTC provides no API for choosing maximum bitrate of the receiving video, we have to
                    // munge the offer SDP and add `b=TIAS` attribute for video section manually to set the maximum bitrate
                    // of the video which we are going to receive.
                    if (subscription.getVideoConsumer().getMaxVideoBitrate() < Int32.max) {
                        localSdpSections[i] = localSdpSections[i] + "b=TIAS:\(subscription.getVideoConsumer().getMaxVideoBitrate())\r\n"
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
