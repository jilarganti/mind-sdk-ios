import RxSwift
import RxCocoa
import WebRTC
import Foundation

class WebRtcPublication: NSObject, StateChangeCallback {
    private static let TAG: String = "mind.WebRtcPublication";
    
    private let url: String;
    private let token: String;
    public var connection: Connection!;

    private var resultObserver: AnyObserver<Bool>!;
    private var recoverDelay = 0;
    private var mode: StreamingMode!
    private var videoDevice: AVCaptureDevice!

    init(url: String, token: String) {
        self.url = url;
        self.token = token;
    }

    func open(mode: StreamingMode, videoDevice: AVCaptureDevice) -> Observable<Bool> {
        Logger.log(WebRtcPublication.TAG, "Open publication to `" + self.url + "`");
        self.mode = mode
        self.videoDevice = videoDevice
        return Observable<Bool>.create({ observer in

            Logger.log(WebRtcPublication.TAG, "set resultObserver")
            self.resultObserver = observer;
            self.openInternal(initialRecoverDelay: 0, token: self.token, mode: mode, videoDevice: videoDevice).subscribe(
                    onNext: { result in
                        self.resultObserver.onNext(result);
                    })
            return Disposables.create()
        })
    }

    func openInternal(initialRecoverDelay: Int, token: String, mode: StreamingMode, videoDevice: AVCaptureDevice) -> Observable<Bool> {
        Logger.log(WebRtcPublication.TAG, "Open publication internal to `" + self.url + "`");
        return Observable<Bool>.create({ observer in
            var recoverDelay = initialRecoverDelay;
            if (self.connection == nil) {
                self.connection = Connection(self)
            } else {
                self.connection.stop();
            }

            if (mode.audio || mode.video) {
                self.connection.enableAudioVideo(mode);
                self.connection.setVideoCapture(videoDevice: videoDevice);
                self.connection.start(serverUrl: self.url + "/publish", token: token, pattern: PubSubPattern.PUBLISH);
            }
            else {
                self.sendUnpublish();
                observer.onNext(true);
            }

            return Disposables.create()
        })
    }

    func sendUnpublish() {
        Logger.log(WebRtcPublication.TAG, "Send unpublish");

        HttpHelper.doPost(url: self.url + "/unpublish", token: self.token, requestBody: [String: Any]()).subscribe(onNext: {
            dictionary in
            //all is ok, nothing to do
        }, onError: {
            error in
            Logger.log(WebRtcPublication.TAG, "Unpublish error: " + error.localizedDescription)
        })
    }

    func stateChanged(state: State, error: ErrorCode) {
        switch (state) {
        case State.IDLE:
            Logger.log(WebRtcPublication.TAG, "State: IDLE")
        case State.CONNECTING:
            Logger.log(WebRtcPublication.TAG, "State: CONNECTING")
        case State.RUNNING:
            self.resultObserver.onNext(true);
            self.recoverDelay = 0;
        case State.CONNECTING_FAILED, State.RUNNING_FAILED:
            self.recoverDelay = min(self.recoverDelay + 1, 10);
            Logger.log(WebRtcPublication.TAG, "WebRTC publication to `" + self.url + "` failed, but it will be recovered in " + self.recoverDelay.description + " seconds")
            self.close();
            self.openInternal(initialRecoverDelay: self.recoverDelay, token: token, mode: self.mode, videoDevice: self.videoDevice).delaySubscription(Double(recoverDelay), scheduler: MainScheduler.instance).subscribe(
                    onNext: { result in
                        self.resultObserver.onNext(result);
                    })
        }
    }

    func close() {

        if (self.connection != nil && self.connection.state != State.IDLE) {
            connection.stop();
        }
    }

}
