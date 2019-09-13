import Foundation

public class ConferenceListener {

    public init() {}

    /**
     * Notifies the local participant about changing the name of the conference. The name of the conference could be
     * changed by the application or by any remote participant who played a role of MODERATOR.
     *
     * @param name The new name of the conference
     */
    public func onConferenceNameChanged(_ name: String) {
        print("Conference listener `onConferenceNameChanged` not overridden")
    }

    /**
     * Notifies the local participant about starting or resuming recording of the conference. The conference recording
     * could be started/resumed by the application or by any remote participant who played a role of MODERATOR.
     */
    public func onConferenceRecordingStarted() {
        print("Conference listener `onConferenceRecordingStarted` method not overridden")
    }

    /**
     * Notifies the local participant about stopping or pausing recording of the conference. The conference recording
     * could be stopped/paused by the application or by any remote participant who played a role of MODERATOR.
     */
    public func onConferenceRecordingStopped() {
        print("Conference listener `onConferenceRecordingStopped` method not overridden")
    }

    /**
     * Notifies the local participant about receiving a new message addressed to all the participants in the conference.
     * The message could be send by any remote participant.
     *
     * @param message The received message
     */
    public func onConferenceMessageReceived(_ message: Message) {
        print("Conference listener `onConferenceMessageReceived` method not overridden")
    }

    /**
     * Notifies the local participant about the end of the conference. The conference could be ended by the application
     * or by any remote participant who played a role of MODERATOR.
     */
    public func onConferenceEnded() {
        print("Conference listener `onConferenceEnded` method not overridden")
    }

    /**
     * Notifies the local participant about a new remote participant who joined the conference.
     *
     * @param participant The remote participant who joined the conference
     */
    public func onParticipantJoined(_ participant: Participant) {
        print("Conference listener `onParticipantJoined` method not overridden")
    }

    /**
     * Notifies the local participant about a remote participant who left the conference on his own will.
     * of MODERATOR.
     *
     * @param participant The local or remote participant who left the conference
     */
    public func onParticipantExited(_ participant: Participant) {
        print("Conference listener `onParticipantExited` method not overridden")
    }

    /**
     * Notifies the local participant about the local or remote participant who was expelled from the conference for by
     * the application or by a remote participant who played a role of MODERATOR.
     *
     * @param participant The local or remote participant who was expelled from the conference
     */
    public func onParticipantExpelled(_ participant: Participant) {
        print("Conference listener `onParticipantExpelled` method not overridden")
    }

    /**
     * Notifies the local participant about changing the name of the local or remote participant. The name of the
     * participant could be changed by himself, by the application or by any remote participant who played a role of
     * MODERATOR. This notification is fired for the local participant only if his name was changed by somebody else.
     *
     * @param participant The local or remote participant whose name was changed
     * @param name        The new name of the participant
     */
    public func onParticipantNameChanged(_ participant: Participant, _ name: String) {
        print("Conference listener `onParticipantNameChanged` method not overridden")
    }

    /**
     * Notifies the local participant about changing the role of the local or remote participant. The role of the
     * participant could be changed by himself, by the application or by any remote participant who played a role of
     * MODERATOR. This notification is fired for the local participant only if his role was changed by somebody else.
     *
     * @param participant     The local or remote participant whose role was changed
     * @param participantRole The new role of the participant
     */
    public func onParticipantRoleChanged(_ participant: Participant, _ participantRole: ParticipantRole) {
        print("Conference listener `onParticipantRoleChanged` method not overridden")
    }

    /**
     * Notifies the local participant about changing the layout of the local or remote participant. The layout of the
     * participant could be changed by himself, by the application or by any remote participant who played a role of
     * MODERATOR. This notification is fired for the local participant only if his layout was changed by somebody else.
     *
     * @param participant The local or remote participant whose layout was changed
     * @param layout The new layout of the participant
     */
    public func onParticipantLayoutChanged(_ participant: Participant, _ layout: ConferenceLayout) {
        print("Conference listener `onParticipantLayoutChanged` method not overridden")
    }

    /**
     * Notifies the local participant about changes in primary media stream of the remote participant. The notification
     * could be about starting streaming the new (previously not streamed) video or audio track, or about stopping
     * streaming the old (previously streamed) video or audio track.
     *
     * @param participant The remote participant whose primary media stream was changed
     */
    public func onParticipantMediaChanged(_ participant: Participant, _ video: Bool, _ audio: Bool) {
        print("Conference listener `onParticipantMediaChanged` method not overridden")
    }

    /**
     * Notifies the local participant about changes in secondary Media stream of the remote participant. The
     * notification could be about starting streaming the new (previously not streamed) video or audio track, or about
     * stopping streaming the old (previously streamed) video or audio track.
     *
     * @param participant The remote participant whose secondary media stream was changed
     */
    public func onParticipantSecondaryMediaChanged(_ participant: Participant, _ video: Bool, _ audio: Bool) {
        print("Conference listener `onParticipantSecondaryMediaChanged` method not overridden")
    }

    /**
     * Notifies the local participant about receiving a new message addressed to him (aka a private message). The
     * message could be send by any remote participant.
     *
     * @param participant The local participant whom the messages is addressed to
     * @param message     The received message
     */
    public func onParticipantMessageReceived(_ participant: Participant, _ message: Message) {
        print("Conference listener `onParticipantMessageReceived` method not overridden")
    }

}
