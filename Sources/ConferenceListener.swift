import Foundation

/**
 * ConferenceListener interface defines a set of methods which are used for notifying {@link
 * Participant local participant} about changes in the {@link Conference}. Notifications are always sent for changes that were caused by
 * the application or by the actions of remote participants, but they are never sent for changes that were caused by
 * the actions of the local participant himself. For example, if the conference was renamed by the remote participant,
 * then {@link ConferenceListener#onConferenceNameChanged} method would be called, but if it was the local participant
 * who renamed the conference by calling {@link Conference#setName} method, then no notification would be sent.
 */

public protocol ConferenceListener {

    /**
     * Notifies the local participant about changing the name of the conference. The name of the conference could be
     * changed by the application or by any remote participant who played a role of MODERATOR.
     *
     * @param name The new name of the conference
     */
    func onConferenceNameChanged(name: String)

    /**
    * Notifies the local participant about starting or resuming recording of the conference. The conference recording
    * could be started/resumed by the application or by any remote participant who played a role of MODERATOR.
    */
    func onConferenceRecordingStarted()

    /**
    * Notifies the local participant about stopping or pausing recording of the conference. The conference recording
    * could be stopped/paused by the application or by any remote participant who played a role of MODERATOR.
    */
    func onConferenceRecordingStopped()

    /**
    * Notifies the local participant about receiving a new message addressed to all the participants in the conference.
    * The message could be send by any remote participant.
    *
    * @param message The received message
    */
    func onConferenceMessageReceived(message: Message)

    /**
    * Notifies the local participant about the end of the conference. The conference could be ended by the application
    * or by any remote participant who played a role of MODERATOR.
    */
    func onConferenceEnded()

    /**
    * Notifies the local participant about a new remote participant who joined the conference.
    *
    * @param participant The remote participant who joined the conference
    */
    func onParticipantJoined(participant: Participant)

    /**
    * Notifies the local participant about a remote participant who left the conference on his own will.
    * of MODERATOR.
    *
    * @param participant The local or remote participant who left the conference
    */
    func onParticipantExited(participant: Participant)

    /**
    * Notifies the local participant about the local or remote participant who was expelled from the conference for by
    * the application or by a remote participant who played a role of MODERATOR.
    *
    * @param participant The local or remote participant who was expelled from the conference
    */
    func onParticipantExpelled(participant: Participant)

    /**
    * Notifies the local participant about changing the name of the local or remote participant. The name of the
    * participant could be changed by himself, by the application or by any remote participant who played a role of
    * MODERATOR. This notification is fired for the local participant only if his name was changed by somebody else.
    *
    * @param participant The local or remote participant whose name was changed
    * @param name        The new name of the participant
    */
    func onParticipantNameChanged(participant: Participant, name: String)

    /**
    * Notifies the local participant about changing the role of the local or remote participant. The role of the
    * participant could be changed by himself, by the application or by any remote participant who played a role of
    * MODERATOR. This notification is fired for the local participant only if his role was changed by somebody else.
    *
    * @param participant     The local or remote participant whose role was changed
    * @param participantRole The new role of the participant
    */
    func onParticipantRoleChanged(participant: Participant, participantRole: ParticipantRole)

    /**
    * Notifies the local participant about changes in primary media stream of the remote participant. The notification
    * could be about starting streaming the new (previously not streamed) video or audio track, or about stopping
    * streaming the old (previously streamed) video or audio track.
    *
    * @param participant The remote participant whose primary media stream was changed
    */
    func onParticipantMediaChanged(participant: Participant, video: Bool, audio: Bool)

    /**
    * Notifies the local participant about changes in secondary Media stream of the remote participant. The
    * notification could be about starting streaming the new (previously not streamed) video or audio track, or about
    * stopping streaming the old (previously streamed) video or audio track.
    *
    * @param participant The remote participant whose secondary media stream was changed
    */
    func onParticipantSecondaryMediaChanged(participant: Participant, video: Bool, audio: Bool)

    /**
    * Notifies the local participant about receiving a new message addressed to him (aka a private message). The
    * message could be send by any remote participant.
    *
    * @param participant The local participant whom the messages is addressed to
    * @param message     The received message
    */
    func onParticipantMessageReceived(participant: Participant, message: Message)

}
