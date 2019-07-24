import RxSwift
import RxCocoa
import Foundation
import WebRTC

public class Participant  : NSObject {
    let conference: Conference;
    public let id: String;
    let url: String;
    var name: String;
    var role: ParticipantRole;
    var online: Bool;


    private let media: StreamingMode;
    private let publication: WebRtcPublication;
    private let subscription: WebRtcSubscription;

    private let secondaryMedia: StreamingMode;
    private let secondaryPublication: WebRtcPublication;
    private let secondarySubscription: WebRtcSubscription;


    init(conference: Conference, id: String, name: String, role: ParticipantRole, online: Bool, media: StreamingMode, secondaryMedia: StreamingMode) {
        self.conference = conference
        self.id = id
        self.url = conference.url + "participants/" + id
        self.name = name
        self.role = role
        self.online = online

        self.media = media
        self.subscription = WebRtcSubscription(url: self.url + "/media", token: self.conference.participantToken);
        self.publication = WebRtcPublication(url: self.url + "/media", token: self.conference.participantToken);

        self.secondaryMedia = secondaryMedia

        self.secondaryPublication = WebRtcPublication(url: self.url + "/secondaryMedia", token: self.conference.participantToken);
        self.secondarySubscription = WebRtcSubscription(url: self.url + "/secondaryMedia", token: self.conference.participantToken);

    }

    public func setMediaStream(mode: StreamingMode, videoDevice: AVCaptureDevice) -> Observable<Bool> {
        if (self.id != self.conference.me.id) {
//            throw MindError.illegalAction("MediaStream can be set for local participant only");
        }
        return self.publication.open(mode: mode, videoDevice: videoDevice);
    }

    public func stop() {
        self.publication.close();
        self.subscription.close();
    }

    func updateEntireModel(participantData: [String: Any], listener: ConferenceListener) {

    }

}
