import Foundation

@available(*, deprecated, message: "Use SessionListener with MindSDK.join2 instead.")
public protocol ConferenceListener {

    @available(*, deprecated)
    func onConferenceNameChanged(_ conference: Conference)

    @available(*, deprecated)
    func onConferenceRecordingStarted(_ conference: Conference)

    @available(*, deprecated)
    func onConferenceRecordingStopped(_ conference: Conference)

    @available(*, deprecated)
    func onConferenceEnded(_ conference: Conference)

    @available(*, deprecated)
    func onParticipantJoined(_ participant: Participant)

    @available(*, deprecated)
    func onParticipantExited(_ participant: Participant)

    @available(*, deprecated)
    func onParticipantNameChanged(_ participant: Participant)

    @available(*, deprecated)
    func onParticipantPriorityChanged(_ participant: Participant)

    @available(*, deprecated)
    func onParticipantRoleChanged(_ participant: Participant)

    @available(*, deprecated)
    func onParticipantLayoutChanged(_ participant: Participant)

    @available(*, deprecated)
    func onParticipantMediaChanged(_ participant: Participant)

    @available(*, deprecated)
    func onParticipantSecondaryMediaChanged(_ participant: Participant)

    @available(*, deprecated)
    func onMeExpelled(_ me: Me)

    @available(*, deprecated)
    func onMeNameChanged(_ me: Me)

    @available(*, deprecated)
    func onMePriorityChanged(_ me: Me)

    @available(*, deprecated)
    func onMeRoleChanged(_ me: Me)

    @available(*, deprecated)
    func onMeLayoutChanged(_ me: Me)

    @available(*, deprecated)
    func onMeReceivedMessageFromApplication(_ me: Me, _ message: String)

    @available(*, deprecated)
    func onMeReceivedMessageFromParticipant(_ me: Me, _ message: String, _ participant: Participant)

}

public extension ConferenceListener {

    func onConferenceNameChanged(_ conference: Conference) {
        print("Conference \(conference.getId()) name changed: " + conference.getName())
    }

    func onConferenceRecordingStarted(_ conference: Conference) {
        print("Conference \(conference.getId()) recording started")
    }

    func onConferenceRecordingStopped(_ conference: Conference) {
        print("Conference \(conference.getId()) recording stopped")
    }

    func onConferenceEnded(_ conference: Conference) {
        print("Conference \(conference.getId()) ended")
    }

    func onParticipantJoined(_ participant: Participant) {
        print("Participant \(participant.getId()) joined")
    }

    func onParticipantExited(_ participant: Participant) {
        print("Participant \(participant.getId()) exited")
    }

    func onParticipantNameChanged(_ participant: Participant) {
        print("Participant \(participant.getId()) name changed: \(participant.getName())")
    }

    func onParticipantPriorityChanged(_ participant: Participant) {
        print("Participant \(participant.getId()) priority changed: \(participant.getPriority())")
    }

    func onParticipantRoleChanged(_ participant: Participant) {
        print("Participant \(participant.getId()) role changed: \(participant.getRole())")
    }

    func onParticipantLayoutChanged(_ participant: Participant) {}

    func onParticipantMediaChanged(_ participant: Participant) {
        print("Participant \(participant.getId()) media changed: \(participant.isStreamingAudio()), \(participant.isStreamingVideo())")
    }

    func onParticipantSecondaryMediaChanged(_ participant: Participant) {
        print("Participant \(participant.getId()) secondary media changed: \(participant.isStreamingSecondaryAudio()), \(participant.isStreamingSecondaryVideo())")
    }

    func onMeExpelled(_ me: Me) {
        print("Me \(me.getId()) expelled")
    }

    func onMeNameChanged(_ me: Me) {
        print("Me \(me.getId()) name changed: \(me.getName())")
    }

    func onMePriorityChanged(_ me: Me) {
        print("Me \(me.getId()) priority changed: \(me.getPriority())")
    }

    func onMeRoleChanged(_ me: Me) {
        print("Me \(me.getId()) role changed: \(me.getRole())")
    }

    func onMeLayoutChanged(_ me: Me) {}

    func onMeReceivedMessageFromApplication(_ me: Me, _ message: String) {
        print("Me \(me.getId()) received message from the application: \(message)")
    }

    func onMeReceivedMessageFromParticipant(_ me: Me, _ message: String, _ participant: Participant) {
        print("Me \(me.getId()) received message from participant \(participant.getId()): \(message)")
    }

}
