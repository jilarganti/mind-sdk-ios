import RxSwift
import RxCocoa
import Starscream
import RxStarscream
import Foundation
import WebRTC

public class Conference : NSObject {
    private static let TAG: String = "mind.Conference";
    
    var id: String
    let url: String;
    let listener: ConferenceListener;
    var profile: ConferenceProfile?;
    var name: String!;
    var participants: Array<Participant>!;
    let messages: Array<Message>;
    var recording: Recording!;
    var me: Participant!;
    var participantId: String!;
    var participantToken: String!;

//    private transient OkHttpClient httpClient;
//    private transient ObservableEmitter<Participant> joinEmitter;
    private var pingSubscription: Disposable!;
    private var subscription: WebRtcSubscription! = nil;
    private var ws: WebSocket!;
    private var lastPongTime: Date!;
    private var closed: Bool = false;

    /**
     * Creates and returns Conference object that represents the conference with a given URL. The second
     * argument used for registering a conference listener which will notify local participant about all the
     * actions of the remote participants. The created object isn't operational till local participant {@link
     * Conference#join joined} conference.
     *
     * @param serverUrl     The URL of the Mind API server
     * @param applicationId The ID of the application
     * @param conferenceId  The ID of the conference
     * @param listener      The conference listener to get notifications about the actions of remote participants
     */

    public init(serverUrl: String, applicationId: String, conferenceId: String, listener: ConferenceListener) {
        self.id = conferenceId;
        self.url = (serverUrl.hasSuffix("/") ? serverUrl : serverUrl + "/") + applicationId + "/" + conferenceId + "/"
        self.listener = listener;
        self.profile = nil;
        self.name = nil;
        self.participants = []
        self.messages = [];
        self.recording = nil;
        self.me = nil;
        self.participantId = nil;
        self.participantToken = nil;
    }


    /**
     * Joins conference on behalf of a local participant with a given ID and token. The joining is asynchronous operation
     * which assumes establishing a connection with the server and loading the current conference state. The method
     * returns a Observable<{@link Participant}> that resolves to a {@link Participant} object which represents the local participant.
     *
     * @param participantId    The ID of the participant who is joining the conference
     * @param participantToken The token of the participant who is joining the conference
     * @return The Observable of a {@link Participant} for the local participant
     */

    public func join(participantId: String, participantToken: String) -> Observable<Participant> {

        self.participantId = participantId
        self.participantToken = participantToken
        self.subscription = WebRtcSubscription(url: self.url + "media", token: participantToken);
        return joinInternal(initialRecoverDelay: 0, participantId: participantId, participantToken: participantToken)
    }

    func joinInternal(initialRecoverDelay: Int, participantId: String, participantToken: String) -> Observable<Participant> {

        return Observable<Participant>.create({ observer in
            let url = URL(string: self.url)!;
            Logger.log(Conference.TAG, "Connecting to websocket by url: " + url.description)
            var request = URLRequest(url: url)
            request.setValue("Bearer " + participantToken, forHTTPHeaderField: "Authorization")
            self.ws = WebSocket(request: request)
            self.ws.connect()
            self.ws.rx.response.subscribe(onNext: { (response: WebSocketEvent) in

                var recoverDelay: Int = initialRecoverDelay;
                self.closed = false;

                switch response {
                case .connected:
                    Logger.log(Conference.TAG, "WebSocket connection opened")
                    self.getConference(detailed: true).subscribe(
                            onNext: { conferenceData in
//                                print(conferenceData)
                                self.updateEntireModel(conferenceData: conferenceData)
                                observer.onNext(self.me);
                            })
                    self.pingSubscription = Observable<Int>.interval(1.0, scheduler: MainScheduler.instance).subscribe(
                            onNext: { iteration in

                                if self.lastPongTime == nil {
                                    self.lastPongTime = Date()
                                }
                                var missedPongCount = ((Date().timeIntervalSince1970 - self.lastPongTime.timeIntervalSince1970));
                                if (missedPongCount <= 3) {
                                    self.ws.write(string: "ping");
                                } else {
                                    Logger.log(Conference.TAG, "WebSocket failed: missed pong");
                                    self.onFailure(recoverDelay);
                                }
                            });
                    recoverDelay = 0;
                case .message(let text):
                    if ("pong" == text) {
                        self.lastPongTime = Date();
                    } else {
                        Logger.log(Conference.TAG, "onMessage: " + text);
                        do {
                            let data = text.data(using: .utf8)!
                            let notification = try JSONSerialization.jsonObject(with: data, options: .allowFragments) as! [String: Any]

                            switch (notification["type"] as! String) {
                            case "created":
                                self.createModelItem(id: notification["location"] as! String, data: notification["resource"] as! [String: Any], fire: true);
                            case "updated":
                                self.updateModelItem(location: notification["location"] as! String, data: notification["resource"] as! [String: Any], fire: true);
                            case "deleted":
                                self.deleteModelItem(location: notification["location"] as! String, fire: true);
                            default:
                                Logger.log(Conference.TAG, "Corrupted message from server: " + text);
                            }
                        } catch let error {
                            Logger.log(Conference.TAG, "Corrupted message from server: " + text);
                        }
                    }

                case .disconnected(let error):
                    Logger.log(Conference.TAG, "WebSocket disconnected")
                    if (self.closed) {
                        return;
                    }
                    var code = 0;
                    if (error != nil) {
                        code = error!._code
                    }
                    Logger.log(Conference.TAG, "WebSocket connection close with code: " + code.description);
                    switch code {
                    case 4000:
                        self.listener.onConferenceEnded();
                    case 4001:
                        self.listener.onParticipantExited(participant: self.me)
                    default:
                        //TODO
                        self.onFailure(recoverDelay);
                    }
                case .data(_):
                    Logger.log(Conference.TAG, "Data")
                case .pong:
                    Logger.log(Conference.TAG, "Pong")
                }
            })
            return Disposables.create()
        })
    }

    private func onFailure(_ recoverDelay: Int) {
        if (self.closed) {
            return;
        }
        let recoverDelay = min(recoverDelay + 1, 10);
        Logger.log(Conference.TAG, "WebSocket connection failed, but it will be recovered in " + recoverDelay.description + " seconds");
        self.exit();
        self.joinInternal(initialRecoverDelay: recoverDelay, participantId: participantId, participantToken: participantToken).delaySubscription(Double(recoverDelay), scheduler: MainScheduler.instance).subscribe();
    }

    func getConference(detailed: Bool) -> Observable<[String: Any]> {
        var request = URLRequest(url: URL(string: self.url + "?detailed=" + detailed.description)!)
        request.addValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer " + self.participantToken, forHTTPHeaderField: "Authorization")
        request.httpMethod = "GET";
        return URLSession.shared.rx.json(request: request).map { any -> [String: Any] in
            any as! [String: Any]
        }
    }

    public func getMediaStream(mode: StreamingMode, layout: ConferenceLayout) -> Observable<RTCVideoTrack> {
        return self.subscription.open(token: self.participantToken, mode: mode, layout: layout);
    }


    func updateEntireModel(conferenceData: [String: Any]) {
        updateConferenceModelItem(conferenceData: conferenceData, fire: false);

        var participants = conferenceData["participants"] as! [[String: Any]];
        for participant in participants {
            let participantId = participant["id"] as! String
            self.updateParticipantModelItem(participantData: participant, fire: false);
            if (participantId == self.participantId) {
                self.me = getParticipantById(participantId: participantId);
            }
        }
    }


    func createModelItem(id: String, data: [String: Any], fire: Bool) {
        if (id.hasPrefix("/participants/")) {
            createParticipantModelItem(participantData: data, fire: fire);
        } else if (id.hasPrefix("/messages/")) {
            //TODO
//            Message message = new Gson().fromJson(dto, Message.class);
//            if (message.isPersistent()) {
//                this.messages.add(message);
//                //                this.index.set(id, message); // FIXME: Do we really need to index messages, since they are never deleted?
//            }
//            if (fire) {
//                this.listener.onConferenceMessageReceived(message);
//            }
        }
    }

    func createParticipantModelItem(participantData: [String: Any], fire: Bool) {

        if (participantData["online"] as! Bool) {
            let participantId = participantData["id"] as! String
            let participantName = participantData["name"] as! String
            let participantRole = ParticipantRole(rawValue: participantData["role"] as! String)!
            let streamingMode = StreamingMode(video: (participantData["media"] as! [String: Bool])["video"]!, audio: (participantData["media"] as! [String: Bool])["audio"]!)
            let secondaryStreamingMode = StreamingMode(video: (participantData["secondaryMedia"] as! [String: Bool])["video"]!, audio: (participantData["secondaryMedia"] as! [String: Bool])["audio"]!)

            var newParticipant = Participant(conference: self, id: participantId, name: participantName, role: participantRole, online: true, media: streamingMode, secondaryMedia: secondaryStreamingMode);
            self.participants.append(newParticipant)
            if (fire) {
                self.listener.onParticipantJoined(participant: newParticipant);
            }
        }
    }

    func updateModelItem(location: String, data: [String: Any], fire: Bool) {
        if ("/" == location) {
            updateConferenceModelItem(conferenceData: data, fire: fire);
        } else if (location.hasPrefix("/participants/")) {
            updateParticipantModelItem(participantData: data, fire: fire);
        }
    }

    func updateConferenceModelItem(conferenceData: [String: Any], fire: Bool) {
        self.id = conferenceData["id"] as! String
        self.profile = ConferenceProfile(rawValue: conferenceData["profile"] as! String)

        var newConferenceName = conferenceData["name"] as! String

        if (self.name != newConferenceName) {
            self.name = newConferenceName;
            if (fire) {
                self.listener.onConferenceNameChanged(name: self.name);
            }
        }

        var recordingLayout = ConferenceLayout(rawValue: (conferenceData["recording"] as! [String: Any])["layout"] as! String)!
        var newRecording = Recording(layout: recordingLayout, started: (conferenceData["recording"] as! [String: Any])["started"] as! Bool)

        if (self.recording == newRecording) {
            self.recording = newRecording;
            if (fire) {
                if (self.recording.started) {
                    self.listener.onConferenceRecordingStarted();
                } else {
                    self.listener.onConferenceRecordingStopped();
                }
            }
        }
    }

    func updateParticipantModelItem(participantData: [String: Any], fire: Bool) {
        let participantId = participantData["id"] as! String
        if (participantData["online"] as! Bool) {
            var savedParticipant = self.getParticipantById(participantId: participantData["id"] as! String);
            if (savedParticipant != nil) {
                savedParticipant!.updateEntireModel(participantData: participantData, listener: listener);
            } else {
                self.createParticipantModelItem(participantData: participantData, fire: fire);
            }
        } else {
            self.deleteParticipantModelItem(participantId: participantId, fire: fire);
        }

    }


    func deleteModelItem(location: String, fire: Bool) {
        if (location.hasPrefix("/participants/")) {
            let id = location.replacingOccurrences(of: "/participants/", with: "");
            if let participant = self.participants.enumerated().first(where: { $0.element.id == participantId }) {
                self.participants.remove(at: participant.offset)
                if (fire) {
                    self.listener.onParticipantExited(participant: participant.element);
                }
            }
        }
    }

//
    func deleteParticipantModelItem(participantId: String, fire: Bool) {
//        let participant = self.getParticipantById(participantId: participantId);

        if let participants = self.participants.enumerated().first(where: { $0.element.id == participantId }) {
            Logger.log(Conference.TAG, "exists")
            // do something with foo.offset and foo.element
        } else {
            Logger.log(Conference.TAG, "not exists")
            // item could not be found
        }


//            if (participant != nil) {
//            self.participants.remove(at: self.participants.штвуfirstIndex(where: participant!));
//            if (fire) {
//                self.listener.onParticipantExited(participant: participant!);
    }


    func getParticipantById(participantId: String) -> Participant? {
        for participant in self.participants {
            if (participant.id == participantId) {
                return participant;
            }
        }
        return nil;
    }


    public func exit() {
        self.closed = true;
        if (self.ws != nil) {
            if (self.pingSubscription != nil) {
                self.pingSubscription.dispose();
                self.pingSubscription = nil;
            }
            if (self.ws != nil) {
                self.ws.disconnect(closeCode: CloseCode.normal.rawValue);
                self.ws = nil;
            }
        }
    }

}
