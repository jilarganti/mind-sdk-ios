import RxSwift
import RxCocoa
import Foundation
import WebRTC

enum PubSubPattern: String {
    case UNDEFINED
    case PUBLISH
    case SUBSCRIBE
}

enum State: String {
    case IDLE
    case CONNECTING
    case CONNECTING_FAILED
    case RUNNING
    case RUNNING_FAILED
}

enum ErrorCode: String {
    case NONE
    case INIT_AUDIO_TRACK
    case INIT_VIDEO_TRACK
    case CREATE_PEERCONNECTION
    case NETWORK_ISNT_AVAILABLE
    case URI_SERVER_DOESNT_ANSWER
    case URI_SERVER_REJECTED_HANDSHAKE
}

private enum RuntimeError: Error {
    case main(message: String)
}

protocol StateChangeCallback {
    func stateChanged(state: State, error: ErrorCode);
}

class Connection: NSObject, RTCPeerConnectionDelegate {

    private static let TAG: String = "mind.Connection";
    
    private let VIDEO_CODEC_VP8: String = "VP8";
    private let VIDEO_CODEC_VP9: String = "VP9";
    private let VIDEO_CODEC_H264: String = "H264";
    private let AUDIO_CODEC_OPUS: String = "opus";
    private let AUDIO_CODEC_ISAC: String = "ISAC";

    private var tag = "Connection"
    private let factory: RTCPeerConnectionFactory!
    private var audioEnabled = true
    private var videoEnabled = true
    private var audioMuted = false
    private var videoMuted = false
    private var serverUrl: String!;
    private var token: String!;
    private var pattern = PubSubPattern.UNDEFINED;
    var state = State.IDLE;
    private var iceGatheringState: RTCIceGatheringState! = nil;
    private var iceConnectionState: RTCIceConnectionState! = nil;
    private var signalingState: RTCSignalingState! = nil;
    private var peerConnection: RTCPeerConnection!;
    private let callback: StateChangeCallback!;
    private var localSdp: RTCSessionDescription!;
    private var localSdpFlag = false;
    private var remoteSdp: RTCSessionDescription!;
    private var remoteSdpFlag = false;
    private var localCandidates: [RTCIceCandidate] = [];
    private var remoteCandidates: [RTCIceCandidate] = [];
    private var audioSource: RTCAudioSource!;
    private var localAudioTrack: RTCAudioTrack!;
    private var videoDevice: AVCaptureDevice!;
    private var videoCapturer: RTCCameraVideoCapturer?
    private var videoSource: RTCVideoSource!;
    private var localMediaStream: RTCMediaStream!;
    public var localVideoTrack: RTCVideoTrack!;
    private var remoteMediaStream: RTCMediaStream!;
    var remoteVideoTrack: RTCVideoTrack!;
//    private var localVideoSender: RTCRtpSender!;
//    private var localAudioSender: RTCRtpSender!;
    private var pcConstraints: RTCMediaConstraints!;
    private var audioConstraints: RTCMediaConstraints!;
    private var iceServers: [RTCIceServer] = [];
    private var sdpMediaConstraints: RTCMediaConstraints!;
    private var layout: ConferenceLayout! = ConferenceLayout.MOSAIC
    private var isStopped = false;

    init(_ callback: StateChangeCallback) {
        self.callback = callback;
        let videoEncoderFactory = RTCDefaultVideoEncoderFactory()
        let videoDecoderFactory = RTCDefaultVideoDecoderFactory()
        self.factory = RTCPeerConnectionFactory(encoderFactory: videoEncoderFactory, decoderFactory: videoDecoderFactory)
    }

    func enableAudioVideo(_ mode: StreamingMode) {
        print("enableAudioVideo: " + mode.audio.description + ", " + mode.video.description);
        let wasChanges = (self.audioEnabled != mode.audio || self.videoEnabled != mode.video);
        self.audioEnabled = mode.audio;
        self.videoEnabled = mode.video;

//        if (wasChanges && pattern != PubSubPattern.UNDEFINED) {
//            Log.w(INSTANCE_TAG, "Connection enableAudioVideo: restart connection to change the enabling for media");
//        }
    }

    func setVideoCapture(videoDevice: AVCaptureDevice) {
        self.videoDevice = videoDevice;
    }

    func setLayout(_ layout: ConferenceLayout) {
        self.layout = layout;
    }

    func start(serverUrl: String, token: String, pattern: PubSubPattern) -> Bool {
        print("Connection start: " + serverUrl + ", " + pattern.rawValue);
        if (pattern == PubSubPattern.UNDEFINED) {
            print("Start: returns false, puttern argument is UNDEFINED")
            return false
        }
        self.serverUrl = serverUrl;
        self.token = token;
        self.pattern = pattern;
        if (pattern == PubSubPattern.PUBLISH) {
            self.tag += ".Publish"
        } else if (pattern == PubSubPattern.SUBSCRIBE) {
            self.tag += ".Subscribe"
        }
        startInternal();

        print("API start: returns true")
        return true;
    }

    func startInternal() {
        self.callStateChangeCallback(state: State.CONNECTING, error: ErrorCode.NONE);
        if (self.isStopped) {
            print("startInternal: connection is stopped");
            return;
        }
        do {

            let rtcConfig = RTCConfiguration()
            // TCP candidates are only useful when connecting to a serverUrl that supports ICE-TCP.
            rtcConfig.tcpCandidatePolicy = RTCTcpCandidatePolicy.enabled
            rtcConfig.continualGatheringPolicy = RTCContinualGatheringPolicy.gatherOnce
            rtcConfig.keyType = RTCEncryptionKeyType.ECDSA
            rtcConfig.iceServers = self.iceServers

            self.pcConstraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: ["DtlsSrtpKeyAgreement": kRTCMediaConstraintsValueTrue])
            self.peerConnection = self.factory.peerConnection(with: rtcConfig, constraints: pcConstraints, delegate: self);
//            if (self.peerConnection == nil) {
//                throw Error("Create Peerconnection failed.");
//            }
            self.localMediaStream = self.factory.mediaStream(withStreamId: "MindRTC.iOS");
//            if (localMediaStream == nil) {
//                throw Error("Create Peerconnection Media Stream failed.");
//            }
        } catch let error {
            print("startInternal: " + error.localizedDescription);
//            callStateChangeCallback(State.CONNECTING_FAILED, Error.CREATE_PEERCONNECTION);
//            isStopped = true;
//            stopInternal();
//            return;
        }

        if (pattern == PubSubPattern.PUBLISH) {
            if (self.audioEnabled) {
                do {
                    // This is for example ...
                    self.audioConstraints = RTCMediaConstraints(mandatoryConstraints: [:], optionalConstraints: [:]);
                    //audioConstraints.mandatory.add(new MediaConstraints.KeyValuePair(AUDIO_ECHO_CANCELLATION_CONSTRAINT, "false"));
                    //audioConstraints.mandatory.add(new MediaConstraints.KeyValuePair(AUDIO_AUTO_GAIN_CONTROL_CONSTRAINT, "false"));
                    //audioConstraints.mandatory.add(new MediaConstraints.KeyValuePair(AUDIO_HIGH_PASS_FILTER_CONSTRAINT, "false"));
                    //audioConstraints.mandatory.add(new MediaConstraints.KeyValuePair(AUDIO_NOISE_SUPPRESSION_CONSTRAINT, "false"));
                    //audioConstraints.mandatory.add(new MediaConstraints.KeyValuePair(AUDIO_LEVEL_CONTROL_CONSTRAINT, "true"));


//                    let audioSession = AVAudioSession.sharedInstance()
//                    try audioSession.setCategory(AVAudioSession.Category.playAndRecord, mode: .spokenAudio, options: .defaultToSpeaker)
//                    try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

                    self.audioSource = self.factory.audioSource(with: audioConstraints);
                    if (audioSource == nil) {
                        throw MindError.runtimeError("Create Audio Source failed.")
                    }
                    self.localAudioTrack = self.factory.audioTrack(with: audioSource, trackId: "MindRTC.iOS.Audio0");
                    if (self.localAudioTrack == nil) {
                        throw MindError.runtimeError("Create Local Audio Track failed.")
                    }
                    self.localAudioTrack.isEnabled = self.audioEnabled
                    self.localMediaStream.addAudioTrack(self.localAudioTrack)
//                    self.peerConnection.add(self.localAudioTrack, streamIds: ["MindRTC.iOS"])

//                    self.localAudioSender = self.peerConnection.sender(withKind: kRTCMediaStreamTrackKindAudio, streamId: "MindRTC.iOS");
//                    self.localAudioSender.track = self.localAudioTrack

                } catch MindError.runtimeError(let errorMessage) {
                    print("startInternal: " + errorMessage);
                    self.callStateChangeCallback(state: State.CONNECTING_FAILED, error: ErrorCode.INIT_AUDIO_TRACK);
                    isStopped = true;
                    stopInternal();
                    return;
                } catch {
                    print("startInternal: unknown error");
                    self.callStateChangeCallback(state: State.CONNECTING_FAILED, error: ErrorCode.INIT_AUDIO_TRACK);
                    isStopped = true;
                    stopInternal();
                    return;
                }
            }
//
            if (videoEnabled) {
                do {
                    if (videoDevice == nil) {
                        print("startInternal: video is enabled but video device are not set, video will be disabled");
                    } else {

                        let videoSource: RTCVideoSource = self.factory.videoSource()
                        self.videoCapturer = RTCCameraVideoCapturer(delegate: videoSource)
                        self.localVideoTrack = self.factory.videoTrack(with: videoSource, trackId: "MindRTC.iOS.Video0")
                        self.localVideoTrack.isEnabled = true;
                        self.peerConnection.add(self.localVideoTrack, streamIds: ["MindRTC.iOS"])
                        self.localMediaStream.addVideoTrack(self.localVideoTrack);

                        //########################
//                        videoCapturer.captureSession.beginConfiguration();
//                        let videoDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .unspecified);
//                        guard
//                                let videoDeviceInput = try? AVCaptureDeviceInput(device: videoDevice!),
//                                videoCapturer.captureSession.canAddInput(videoDeviceInput)
//                                else {
//                            return
//                        }
//                        videoCapturer.captureSession.addInput(videoDeviceInput)
//                        videoCapturer.captureSession.commitConfiguration()
                        //########################

//                        let formats = RTCCameraVideoCapturer.supportedFormats(for: videoDevice!)

                        var selectedFormat: AVCaptureDevice.Format? = nil;
                        for format in RTCCameraVideoCapturer.supportedFormats(for: videoDevice!) {
                            if (format.mediaType == AVMediaType.video && CMVideoFormatDescriptionGetDimensions(format.formatDescription).width == 640) {
                                selectedFormat = format;
                                break
                            }
                        }

                        // choose highest fps
                        let fps = selectedFormat!.videoSupportedFrameRateRanges.sorted {
                            return $0.maxFrameRate < $1.maxFrameRate
                        }.last!

                        print("Selected video format: " + selectedFormat!.description)

                        self.videoCapturer!.startCapture(with: videoDevice!, format: selectedFormat!, fps: Int(fps.maxFrameRate), completionHandler: { error in
                            print("Capturing started");
                        })

                        if (self.localVideoTrack == nil) {
                            throw MindError.runtimeError("Create Local Video Track failed.")
                        }

//                        self.peerConnection.add(self.localAudioTrack, streamIds: ["MindRTC.iOS"])

//                        self.localVideoSender = self.peerConnection.sender(withKind: kRTCMediaStreamTrackKindVideo, streamId: "MindRTC.iOS")
//                        self.localVideoSender.track = self.localVideoTrack


//                        for sender in self.peerConnection.senders {
//                            print("Sender: " + sender.description)
//                            if (sender.track != nil) {
//                                let trackType: String? = sender.track?.kind;
//                                if ("video" == trackType) {
//                                    print("Found video sender.");
//                                    localVideoSender = sender;
//                                    break;
//                                }
//                            }
//                        }
                    }
                } catch MindError.runtimeError(let errorMessage) {
                    print("startInternal: " + errorMessage);
                    callStateChangeCallback(state: State.CONNECTING_FAILED, error: ErrorCode.INIT_VIDEO_TRACK);
                    isStopped = true;
                    stopInternal();
                    return;
                } catch {
                    print("startInternal: Failed");
                    callStateChangeCallback(state: State.CONNECTING_FAILED, error: ErrorCode.INIT_VIDEO_TRACK);
                    isStopped = true;
                    stopInternal();
                    return;
                }
            }
            print("PeerConnection senders: " + peerConnection.senders.count.description)
        }

        do {
            self.peerConnection.add(self.localMediaStream)
//            self.sdpMediaConstraints = RTCMediaConstraints();
            if (self.pattern == PubSubPattern.PUBLISH) {
                self.sdpMediaConstraints = RTCMediaConstraints(mandatoryConstraints: ["OfferToReceiveAudio": "false", "OfferToReceiveVideo": "false"], optionalConstraints: [:])
            } else if (self.pattern == PubSubPattern.SUBSCRIBE) {
                self.sdpMediaConstraints = RTCMediaConstraints(mandatoryConstraints: ["OfferToReceiveAudio": "true", "OfferToReceiveVideo": "true"], optionalConstraints: [:])
            }
            self.peerConnection.offer(for: sdpMediaConstraints) { sdp, error in
                if (error != nil) {
                    self.onCreateSdpFailed(error!)
                } else {
                    self.onCreateSdp(sdp!)
                }
            }
        } catch let error {
            print("startInternal: " + error.localizedDescription);
            self.callStateChangeCallback(state: State.CONNECTING_FAILED, error: ErrorCode.CREATE_PEERCONNECTION);
            self.isStopped = true;
            self.stopInternal();
            return;
        }
    }

    func onCreateSdp(_ sdp: RTCSessionDescription) {
//        print("onCreateSdp: " + sdp.sdp);
        print("onCreateSdp");
        if (self.isStopped) {
            print("onCreateSdp: connection is stopped");
            return;
        }
        if (self.peerConnection == nil) {
            print("onCreateSuccessInternal: peerConnection is equal to null");
            return;
        }
        do {
            if (self.localSdp != nil) {
                throw RuntimeError.main(message: "Double local SDP");
            }
            var sdpDescription = sdp.sdp;
            if (self.audioEnabled) {
//                sdpDescription = preferCodec(sdpDescription: sdpDescription, codec: AUDIO_CODEC_OPUS, isAudio: true);
            }
            if (self.videoEnabled) {
//                sdpDescription = preferCodec(sdpDescription: sdpDescription, codec: VIDEO_CODEC_VP8, isAudio: false);
            }
            self.localSdp = RTCSessionDescription(type: sdp.type, sdp: sdpDescription);
//            print("onCreateSuccessInternal: set local sp type" + String(sdp.type.rawValue) + "\n" + sdp.description);
            print("onCreateSuccessInternal: set local sp type" + String(sdp.type.rawValue));
            self.peerConnection.setLocalDescription(self.localSdp, completionHandler: {
                error in
                if (error != nil) {
                    print("SET SDP SUCCESS")
                }
            })
        } catch RuntimeError.main(let message) {
            print("onCreateSdpError: " + message);
            self.callStateChangeCallback(state: State.CONNECTING_FAILED, error: ErrorCode.CREATE_PEERCONNECTION);
            self.isStopped = true;
            self.stopInternal();
        } catch {
            print("onCreateSdpError");
            self.callStateChangeCallback(state: State.CONNECTING_FAILED, error: ErrorCode.CREATE_PEERCONNECTION);
            self.isStopped = true;
            self.stopInternal();
        }
    }

    func onCreateSdpFailed(_ error: Error) {
        print("onCreateSdpFailed");
        if (!self.isStopped && self.peerConnection != nil) {
            self.callStateChangeCallback(state: State.CONNECTING_FAILED, error: ErrorCode.NETWORK_ISNT_AVAILABLE);
            self.isStopped = true;
            self.stopInternal();
        }
    }


    func onSetSdp() {
        print("onSetSdp");
        if (self.isStopped) {
            print("onSetSdp: connection is stopped");
            return;
        }
        if (self.peerConnection == nil) {
            print("onSetSdp: peerConnection is equal to null");
            return;
        }
        if (self.peerConnection.remoteDescription == nil) {
            if (self.localSdpFlag) {
                print("onSetSdp: repeated call for local SDP, ignore");
            } else {
                self.localSdpFlag = true;
                print("onSetSdp: local SDP set succesfully");
            }
        } else {
            if (self.remoteSdpFlag) {
                print("onSetSuccessInternal: repeated call for remote SDP, ignore");
            } else {
                self.remoteSdpFlag = true;
                print("onSetSuccessInternal: remote SDP set succesfully");
                self.addRemoteIceCandidatesInternal();
            }
        }
    }

    func prepareAndSendSdpOffer() {
        print("prepareAndSendSdpOffer");
        var candidates = getLocalCandidates();
        if (candidates.count == 0) {
            print("No local Ice candidates have been discovered!");
            return;
        }


        var candidatesArrayDictionary: [Any] = [];
        for iceCandidate in candidates {

            candidatesArrayDictionary.append([
                "candidate": iceCandidate.sdp,
                "sdpMid": iceCandidate.sdpMid,
                "sdpMLineIndex": iceCandidate.sdpMLineIndex
            ])
        }

        let requestDictionary: [String: Any] = [
            "candidates": candidatesArrayDictionary,
            "sdp": self.getLocalSdpDescription(),
            "type": "offer",
            "layout": self.layout.rawValue
        ]

        HttpHelper.doPost(url: self.serverUrl, token: self.token, requestBody: requestDictionary).subscribe(onNext: {
            dictionary in
            self.handleRemoteSdp(remoteSdpResponse: dictionary);
        }, onError: {
            error in
            print(error.localizedDescription)
            self.callStateChangeCallback(state: State.RUNNING_FAILED, error: ErrorCode.NONE);
        })
    }

    func handleRemoteSdp(remoteSdpResponse: [String: Any]) {
        if (self.remoteSdpFlag) {
            print("Double SDP field in serverUrl answer");
        }
        let remoteSdp = RTCSessionDescription(type: RTCSdpType.answer, sdp: remoteSdpResponse["sdp"] as! String);
//        print("handleRemoteSdp: receives remote " + remoteSdp.description);
        print("handleRemoteSdp");
        if (!self.setRemoteSdp(sdp: remoteSdp)) {
            print("handleRemoteSdp: connection is stopped, don't wait remote candidates from serverUrl");
            return;
        }
        remoteSdpFlag = true;

        let candidates: [[String: Any]] = remoteSdpResponse["candidates"] as! [[String: Any]];
        for candidate in candidates {
            var rtcIceCandidate: RTCIceCandidate = RTCIceCandidate(sdp: candidate["candidate"] as! String, sdpMLineIndex: candidate["sdpMLineIndex"] as! Int32, sdpMid: candidate["sdpMid"] as! String)
//            print("onIceGatheringChangeToCompleteInternal: receives remote candidate " + rtcIceCandidate.description);
            print("onIceGatheringChangeToCompleteInternal: receives remote candidate");
            if (!addRemoteCandidate(candidate: rtcIceCandidate)) {
                print("handleRemoteSdp: connection is stopped, don't wait next remote candidates from serverUrl");
            }
        }
    }

    func addRemoteCandidate(candidate: RTCIceCandidate) -> Bool {
        print("addRemoteCandidate");

        if (self.isStopped) {
            print("addRemoteCandidate: returns false, connection is stopped");
            return false;
        }
        self.remoteCandidates.append(candidate)
        if (self.remoteSdpFlag) {
            self.addRemoteIceCandidatesInternal();
        }
        print("addRemoteCandidate: returns true");
        return true;
    }

    func setRemoteSdp(sdp: RTCSessionDescription) -> Bool {
        print("setRemoteSdp");
        if (self.isStopped) {
            print("setRemoteSdp: returns false, connection is stopped");
            return false;
        }
        if (self.remoteSdp != nil) {
            print("Double SDP field in serverUrl answer");
        }
        self.remoteSdp = sdp;
        self.setRemoteSdpInternal();
        print("setRemoteSdp: returns true");
        return true;
    }

    func setRemoteSdpInternal() {
        print("setRemoteSdpInternal");
        if (self.isStopped) {
            print("setRemoteSdpInternal: connection is stopped");
            return;
        }
        if (self.peerConnection == nil) {
            print("setRemoteSdpInternal: peerConnection is equal to null");
            return;
        }
        var sdpDescription = remoteSdp.sdp;
        if (self.audioEnabled) {
//                sdpDescription = preferCodec(sdpDescription, AUDIO_CODEC_OPUS, true);
        }
        if (self.videoEnabled) {
//                sdpDescription = preferCodec(sdpDescription, VIDEO_CODEC_VP8, false);
        }
        self.remoteSdp = RTCSessionDescription(type: remoteSdp.type, sdp: sdpDescription);
        print("setRemoteSdpInternal: set remote " + String(remoteSdp.type.rawValue));
        self.peerConnection.setRemoteDescription(remoteSdp) {
            error in
            if (error == nil) {
                print("setRemoteSdpInternal: success");
            } else {
                print("setRemoteSdpInternal: " + error!.localizedDescription);
            }
        };
    }

    func getLocalCandidates() -> [RTCIceCandidate] {
        if (self.isStopped) {
            print("getLocalCandidates: returns null, connection is stopped");
            return [];
        }
        print("getLocalCandidates: returns " + String(self.localCandidates.count));
        return localCandidates;
    }

    func getLocalSdpDescription() -> String {
        print("getLocalSdpDescription");
        if (self.isStopped) {
            print("getLocalSdpDescription: returns null, connection is stopped");
            return "";
        }
        if (self.localSdp == nil) {
            print("Connection isn't stopped but localSdp is null");
        }
        print("getLocalSdpDescription: returns offer SDP description");
        return self.localSdp.sdp.replacingOccurrences(of: "\\\\", with: "\\");
    }

    func addRemoteIceCandidatesInternal() {
        print("addRemoteIceCandidatesInternal");
        if (self.isStopped) {
            print("addRemoteIceCandidatesInternal: connection is stopped");
            return;
        }
        if (self.peerConnection == nil) {
            print("addRemoteIceCandidatesInternal: peerConnection is equal to null");
            return;
        }
        do {
            if (self.remoteCandidates.count == 0) {
                print("addRemoteIceCandidatesInternal: there are no remote candidates in the list");
            } else {
                for candidate in self.remoteCandidates {
//                    print("addRemoteIceCandidatesInternal: add remote candidate\n\t" + candidate.description);
                    print("addRemoteIceCandidatesInternal: add remote candidate");
                    self.peerConnection.add(candidate);
                }
            }
            self.remoteCandidates = [];
        } catch {
            print("addRemoteIceCandidatesInternal: adding remote IceCandidate failed");
            self.callStateChangeCallback(state: State.CONNECTING_FAILED, error: ErrorCode.NETWORK_ISNT_AVAILABLE);
            self.isStopped = true;
            self.stopInternal();
        }
    }


    func callStateChangeCallback(state: State, error: ErrorCode) {
        print("callStateChangeCallback: " + state.rawValue + ", error: " + error.rawValue);
        let stateChanged = (self.state != state);
        self.state = state;

        //TODO make it async
        if (stateChanged != nil) {
            self.callback.stateChanged(state: state, error: error);
        }
    }


    func stop() {
        print("Connection stop")
        tag = "Connection"
        self.serverUrl = nil;
        self.pattern = PubSubPattern.UNDEFINED;
        self.isStopped = true;
        stopInternal();
    }

    func stopInternal() {
        print("Connection stop internal")
        self.iceGatheringState = nil;
        self.iceConnectionState = nil;
        self.signalingState = nil;
        if (self.peerConnection != nil) {
            self.peerConnection.close();
            self.peerConnection = nil;
        }
        self.localSdp = nil;
        self.localSdpFlag = false;
        self.remoteSdp = nil;
        self.remoteSdpFlag = false;
        self.localCandidates = [];
        self.remoteCandidates = [];
        self.audioSource = nil;
        self.localAudioTrack = nil;
        self.videoDevice = nil;
        self.videoSource = nil;
        self.localMediaStream = nil;
        self.localVideoTrack = nil;
        self.remoteMediaStream = nil;
        self.remoteVideoTrack = nil;
//        self.localVideoSender = nil;
//        self.localAudioSender = nil;
        self.pcConstraints = nil;
        self.audioConstraints = nil;
        self.sdpMediaConstraints = nil;
        self.callStateChangeCallback(state: State.IDLE, error: ErrorCode.NONE);
        self.isStopped = false;
    }


    func peerConnection(_ peerConnection: RTCPeerConnection, didChange stateChanged: RTCSignalingState) {
        print("onSignalingChange: " + self.toString(self.signalingState) + " -> " + self.toString(stateChanged))
        self.signalingState = stateChanged;
    }

    func peerConnection(_ peerConnection: RTCPeerConnection, didAdd stream: RTCMediaStream) {
//        print("onAddStream: " + stream.description)
        print("onAddStream: " + stream.streamId + " audio:" + String(stream.audioTracks.count) + " video: " + String(stream.videoTracks.count))
        if (self.isStopped) {
            print("onAddStreamInternal: connection is stopped");
            return;
        }
        if (self.pattern == PubSubPattern.SUBSCRIBE && stream.videoTracks.count > 0) {
            self.remoteMediaStream = stream;
            self.remoteVideoTrack = stream.videoTracks[0];
        }
    }

    func peerConnection(_ peerConnection: RTCPeerConnection, didRemove stream: RTCMediaStream) {
        print("onRemoveStreamInternal: " + stream.description);
        self.remoteMediaStream = nil;
        self.remoteVideoTrack = nil;
    }

    func peerConnectionShouldNegotiate(_ peerConnection: RTCPeerConnection) {
        print("onRenegotiationNeeded: we don't support it")
    }

    func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceConnectionState) {
        print("onIceConnectionChange: " + self.toString(self.iceConnectionState) + " -> " + self.toString(newState));
        if (self.isStopped) {
            print("onIceConnectionChangeInternal: connection is stopped");
            return;
        }
        if (newState == RTCIceConnectionState.connected) {
            self.callStateChangeCallback(state: State.RUNNING, error: ErrorCode.NONE);
        } else if (newState == RTCIceConnectionState.failed) {
            self.isStopped = true;
            self.callStateChangeCallback(state: State.RUNNING_FAILED, error: ErrorCode.NONE);
        } else if (newState == RTCIceConnectionState.disconnected) {
            self.isStopped = true;
            self.callStateChangeCallback(state: State.IDLE, error: ErrorCode.NONE);
        }
        self.iceConnectionState = newState;
        if (self.isStopped) {
            self.stopInternal();
        }
    }

    func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceGatheringState) {
        print("onIceGatheringChange: " + self.toString(self.iceGatheringState) + " -> " + self.toString(newState));
        self.iceGatheringState = newState;
        if (RTCIceGatheringState.complete == newState) {
            self.prepareAndSendSdpOffer();
        }
    }

    func peerConnection(_ peerConnection: RTCPeerConnection, didGenerate candidate: RTCIceCandidate) {
//        print("onLocalIceCandidate: " + candidate.description);
        print("onLocalIceCandidate");
        localCandidates.append(candidate);
    }

    func peerConnection(_ peerConnection: RTCPeerConnection, didRemove candidates: [RTCIceCandidate]) {
        print("onIceCandidatesRemoved: we don't support it")
    }

    func peerConnection(_ peerConnection: RTCPeerConnection, didOpen dataChannel: RTCDataChannel) {
        print("onDataChannel: " + dataChannel.description)
    }

//    func preferCodec(sdpDescription: String, codec: String, isAudio: Bool) -> String {
//        var lines: [String] = sdpDescription.components(separatedBy: "\r\n");
//        var mLineIndex = -1;
//        var codecRtpMap: String! = nil;
//        // a=rtpmap:<payload type> <encoding name>/<clock rate> [/<encoding parameters>]
//        var regex = "^a=rtpmap:(\\d+) " + codec + "(/\\d+)+[\r]?$";
//        let codecPattern = try! NSRegularExpression(pattern: regex)
//        var mediaDescription = "m=video ";
//
//        if (isAudio) {
//            mediaDescription = "m=audio ";
//        }
//
//        for (index, element) in lines.enumerated() {
//            if (mLineIndex != -1 && codecRtpMap != nil) {
//                break;
//            }
//
//            if (element.hasPrefix(mediaDescription)) {
//                mLineIndex = index;
//                continue;
//            }
//
//            do {
//                let resultsRange = codecPattern.rangeOfFirstMatch(in: element, range: NSMakeRange(0, element.count))
//
//
//                Range<String.Index>(start: resultsRange.startIndex, end: resultsRange.endIndex)
//                let range = Range(nsrange, in: self)
//
//                element.substring(with: resultsRange);
//            } catch let error {
//                print("invalid regex: \(error.localizedDescription)")
//            }
//        }
//
//        print("ALZA: " + codecRtpMap)
//
////        if (mLineIndex == -1) {
////            return sdpDescription;
////        }
////        if (codecRtpMap == null) {
////            return sdpDescription;
////        }
////        String[] origMLineParts = lines[mLineIndex].split(" ");
////        if (origMLineParts.length > 3) {
////            StringBuilder newMLine = new StringBuilder();
////            int origPartIndex = 0;
////            // Format is: m=<media> <port> <proto> <fmt> ...
////            newMLine.append(origMLineParts[origPartIndex++]).append(" ");
////            newMLine.append(origMLineParts[origPartIndex++]).append(" ");
////            newMLine.append(origMLineParts[origPartIndex++]).append(" ");
////            newMLine.append(codecRtpMap);
////            for (;
////            origPartIndex < origMLineParts.length;
////            origPartIndex++)
////            {
////                if (!origMLineParts[origPartIndex].equals(codecRtpMap)) {
////                    newMLine.append(" ").append(origMLineParts[origPartIndex]);
////                }
////            }
////            lines[mLineIndex] = newMLine.toString();
////        }
////        StringBuilder newSdpDescription = new StringBuilder();
////        for (String line : lines)
////        {
////            newSdpDescription.append(line).append("\r\n");
////        }
////        return newSdpDescription.toString();
//        return "";
//    }


    func toString(_ state: RTCSignalingState?) -> String {
        if (state == nil) {
            return "unknown"
        }
        switch state! {
        case RTCSignalingState.stable:
            return "stable"
        case RTCSignalingState.haveLocalOffer:
            return "haveLocalOffer"
        case RTCSignalingState.haveLocalPrAnswer:
            return "haveLocalPrAnswer"
        case RTCSignalingState.haveRemoteOffer:
            return "haveRemoteOffer"
        case RTCSignalingState.haveRemotePrAnswer:
            return "haveRemotePrAnswer"
        case RTCSignalingState.closed:
            return "closed"
        default:
            return "unknown"
        }
    }

    func toString(_ state: RTCIceGatheringState?) -> String {
        if (state == nil) {
            return "unknown"
        }
        switch state! {
        case RTCIceGatheringState.new:
            return "new"
        case RTCIceGatheringState.gathering:
            return "gathering"
        case RTCIceGatheringState.complete:
            return "complete"
        default:
            return "unknown"
        }
    }

    func toString(_ state: RTCIceConnectionState?) -> String {
        if (state == nil) {
            return "unknown"
        }
        switch state! {
        case RTCIceConnectionState.new:
            return "new"
        case RTCIceConnectionState.checking:
            return "checking"
        case RTCIceConnectionState.connected:
            return "connected"
        case RTCIceConnectionState.completed:
            return "completed"
        case RTCIceConnectionState.failed:
            return "failed"
        case RTCIceConnectionState.disconnected:
            return "disconnected"
        case RTCIceConnectionState.closed:
            return "closed"
        case RTCIceConnectionState.count:
            return "count"
        default:
            return "unknown"
        }
    }

}
