import RxSwift
import RxCocoa
import WebRTC
import Foundation

class WebRtcSubscription: NSObject, StateChangeCallback {
    private static let TAG: String = "mind.WebRtcSubscription";
    
    private let url: String;
    private let token: String;
    private var connection: Connection!;
    private var videoTrackObserver: AnyObserver<RTCVideoTrack>!;
    private var recoverDelay = 0;
    private var mode: StreamingMode!
    private var layout: ConferenceLayout!

    init(url: String, token: String) {
        self.url = url
        self.token = token
    }

    func open(token: String, mode: StreamingMode, layout: ConferenceLayout?) -> Observable<RTCVideoTrack> {
        Logger.log(WebRtcSubscription.TAG, "Subscribe to: " + self.url);
        self.mode = mode
        self.layout = layout == nil ? ConferenceLayout.MOSAIC : layout!
        return Observable<RTCVideoTrack>.create({ observer in
            self.videoTrackObserver = observer;
            self.openInternal(initialRecoverDelay: 0, token: token, mode: mode, layout: self.layout).subscribe(
                    onNext: { videoTrack in
                        self.videoTrackObserver.onNext(videoTrack)
                    })
            return Disposables.create()
        })
    }

    func openInternal(initialRecoverDelay: Int, token: String, mode: StreamingMode, layout: ConferenceLayout) -> Observable<RTCVideoTrack> {
        Logger.log(WebRtcSubscription.TAG, "Subscribe internal to: " + self.url);
        return Observable<RTCVideoTrack>.create({ observer in
            var recoverDelay = initialRecoverDelay;
            self.connection = Connection(self)
            self.connection.enableAudioVideo(mode);
            self.connection.setLayout(layout);
            self.connection.start(serverUrl: self.url + "/subscribe", token: token, pattern: PubSubPattern.SUBSCRIBE);
            return Disposables.create()
        })
    }

    func stateChanged(state: State, error: ErrorCode) {
        switch (state) {
        case State.IDLE:
            Logger.log(WebRtcSubscription.TAG, "State: IDLE")
        case State.CONNECTING:
            Logger.log(WebRtcSubscription.TAG, "State: CONNECTING")
        case State.RUNNING:
            print(self.videoTrackObserver);
            print(self.connection.remoteVideoTrack);
            self.videoTrackObserver.onNext(self.connection.remoteVideoTrack);
            self.recoverDelay = 0;
        case State.CONNECTING_FAILED, State.RUNNING_FAILED:
            self.recoverDelay = min(self.recoverDelay + 1, 10);
            Logger.log(WebRtcSubscription.TAG, "WebRTC subscription to `" + self.url + "` failed, but it will be recovered in " + self.recoverDelay.description + " seconds")
            self.close();
            self.openInternal(initialRecoverDelay: self.recoverDelay, token: token, mode: self.mode, layout: self.layout).delaySubscription(Double(recoverDelay), scheduler: MainScheduler.instance).subscribe(
                    onNext: { videoTrack in
                        self.videoTrackObserver.onNext(videoTrack);
                    })
        }
    }

//
//boolean isClosed()
//{
//    return connection.getState() == Connection.State.CONNECTING_FAILED || connection.getState() == Connection.State.CONNECTING_FAILED || connection.getState() == Connection.State.IDLE;
//}
//
//StreamingMode getMode()
//{
//    return new StreamingMode(connection.videoEnabled(), connection.audioEnabled());
//}
//
//VideoTrack getVideoTrack()
//{
//    return connection.getRemoteVideoTrack();
//}
//
    func close() {
        if (self.connection != nil && self.connection.state != State.IDLE) {
            connection.stop();
        }
    }
}
