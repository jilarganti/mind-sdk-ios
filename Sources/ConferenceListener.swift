import Foundation

/**
 * ConferenceListener can be used for getting notifications of all changes in the [Conference](x-source-tag://Conference)
 * that were made by the application and remote participants. For example, if one of the remote participants who played
 * a role of a [moderator](x-source-tag://ParticipantRole.MODERATOR) changed the name of the conference, then
 * [onConferenceNameChanged](x-source-tag://ConferenceListener.onConferenceNameChanged)  method of the listener
 * would be called.
 */
open class ConferenceListener {

    public init() {}

    @available(*, deprecated, message: "Use onConferenceNameChanged(_ conference: Conference) instead")
    open func onConferenceNameChanged(_ name: String) {}

    /**
     * This method is called when the name of the conference is changed by either the application or
     * a [moderator](x-source-tag://ParticipantRole.MODERATOR).
     *
     * - Parameter conference: The conference which name was changed.
     *
     * - Tag: ConferenceListener.onConferenceNameChanged
     */
    open func onConferenceNameChanged(_ conference: Conference) {
        print("Conference listener `onConferenceNameChanged` not overridden")
        onConferenceNameChanged(conference.getName())
    }

    @available(*, deprecated, message: "Use onConferenceRecordingStarted(_ conference: Conference) instead")
    open func onConferenceRecordingStarted() {}

    /**
     * This method is called when the recording of the conference is started or resumed by either the application or
     * a [moderator](x-source-tag://ParticipantRole.MODERATOR).
     *
     * - Parameter conference: The conference the recording of which was started or resumed.
     */
    open func onConferenceRecordingStarted(_ conference: Conference) {
        print("Conference listener `onConferenceRecordingStarted` method not overridden")
        onConferenceRecordingStarted()
    }

    @available(*, deprecated, message: "Use onConferenceRecordingStopped(_ conference: Conference) instead")
    open func onConferenceRecordingStopped() {}

    /**
     * This method is called when the recording of the conference is paused or stopped by either the application or
     * a [moderator](x-source-tag://ParticipantRole.MODERATOR).
     *
     * - Parameter conference: The conference the recording of which was paused or stopped.
     */
    open func onConferenceRecordingStopped(_ conference: Conference) {
        print("Conference listener `onConferenceRecordingStopped` method not overridden")
        onConferenceRecordingStopped()
    }

    @available(*, deprecated, message: "Use onMeReceivedMessageFromApplication or onMeReceivedMessageFromParticipant instead")
    open func onConferenceMessageReceived(_ message: Message) {}

    @available(*, deprecated, message: "Use onConferenceEnded(_ conference: Conference) instead")
    open func onConferenceEnded() {}

    /**
     * This method is called when the conference is ended by the application.
     *
     * - Parameter conference: The conference that was ended.
     */
    open func onConferenceEnded(_ conference: Conference) {
        print("Conference listener `onConferenceEnded` method not overridden")
        onConferenceEnded()
    }

    /**
     * This method is called when a remote participant joins the conference.
     *
     * - Parameter participant: The remote participant who joined the conference.
     */
    open func onParticipantJoined(_ participant: Participant) {
        print("Conference listener `onParticipantJoined` method not overridden")
    }

    /**
     * This method is called when a remote participant leaves the conference because of his own will or because the
     * application expelled him.
     *
     * - Parameter participant: The remote participant who left the conference.
     */
    open func onParticipantExited(_ participant: Participant) {
        print("Conference listener `onParticipantExited` method not overridden")
    }

    @available(*, deprecated, message: "Use onMeExpelled instead")
    open func onParticipantExpelled(_ participant: Participant) {}

    @available(*, deprecated, message: "Use onParticipantNameChanged(_ participant: Participant) instead")
    open func onParticipantNameChanged(_ participant: Participant, _ name: String) {}

    /**
     * This method is called when the name of a remote participant is changed by the application or by
     * a [moderator](x-source-tag://ParticipantRole.MODERATOR) or by the participant himself.
     *
     * - Parameter participant: The remote participant whose name was changed.
     */
    open func onParticipantNameChanged(_ participant: Participant) {
        print("Conference listener `onParticipantNameChanged` method not overridden")
        onParticipantNameChanged(participant, participant.getName())
    }

    @available(*, deprecated, message: "Use onParticipantRoleChanged(_ participant: Participant) instead")
    open func onParticipantRoleChanged(_ participant: Participant, _ participantRole: ParticipantRole) {}

    /**
     * This method is called when the role of a remote participant is changed by either the application or
     * a [moderator](x-source-tag://ParticipantRole.MODERATOR).
     *
     * - Parameter participant: The remote participant whose role was changed.
     */
    open func onParticipantRoleChanged(_ participant: Participant) {
        print("Conference listener `onParticipantRoleChanged` method not overridden")
        onParticipantRoleChanged(participant, participant.getRole())
    }

    @available(*, deprecated, message: "Use onParticipantLayoutChanged(_ participant: Participant) instead")
    open func onParticipantLayoutChanged(_ participant: Participant, _ layout: ConferenceLayout) {}

    /**
     * This method is called when the layout of a remote participant is changed by the application or by
     * a [moderator](x-source-tag://ParticipantRole.MODERATOR) or by the participant himself.
     *
     * - Parameter participant: The remote participant whose layout was changed.
     */
    open func onParticipantLayoutChanged(_ participant: Participant) {
        print("Conference listener `onParticipantLayoutChanged` method not overridden")
        onParticipantLayoutChanged(participant, participant.getLayout())
    }

    @available(*, deprecated, message: "Use onParticipantMediaChanged(_ participant: Participant) instead")
    open func onParticipantMediaChanged(_ participant: Participant, _ video: Bool, _ audio: Bool) {}

    /**
     * This method is called when a remote participant starts or stops streaming his primary audio or/and video.
     *
     * - Parameter participant: The remote participant who started or stopped streaming his primary audio or/and video.
     */
    open func onParticipantMediaChanged(_ participant: Participant) {
        print("Conference listener `onParticipantMediaChanged` method not overridden")
        onParticipantMediaChanged(participant, participant.isStreamingVideo(), participant.isStreamingAudio())
    }

    @available(*, deprecated, message: "Use onParticipantSecondaryMediaChanged(_ participant: Participant) instead")
    open func onParticipantSecondaryMediaChanged(_ participant: Participant, _ video: Bool, _ audio: Bool) {}

    /**
     * This method is called when a remote participant starts or stops streaming his secondary audio or/and video.
     *
     * - Parameter participant: The remote participant who started or stopped streaming his secondary audio or/and video.
     */
    open func onParticipantSecondaryMediaChanged(_ participant: Participant) {
        print("Conference listener `onParticipantSecondaryMediaChanged` method not overridden")
        onParticipantSecondaryMediaChanged(participant, participant.isStreamingSecondaryVideo(), participant.isStreamingSecondaryAudio())
    }

    /**
     * This method is called when the local participant is expelled from the conference by the application only.
     *
     * - Parameter me: The local participant who was expelled from the conference.
     */
    open func onMeExpelled(_ me: Me) {
        print("Conference listener `onMeExpelled` method not overridden")
        onParticipantExpelled(me)
    }

    /**
     * This method is called when the name of the local participant is changed by either the application or
     * a [moderator](x-source-tag://ParticipantRole.MODERATOR).
     *
     * - Parameter me: The local participant whose name was changed.
     */
    open func onMeNameChanged(_ me: Me) {
        print("Conference listener `onMeNameChanged` method not overridden")
        onParticipantNameChanged(me, me.getName())
    }

    /**
     * This method is called when the role of the local participant is changed by either the application or
     * a [moderator](x-source-tag://ParticipantRole.MODERATOR).
     *
     * - Parameter me: The local participant whose role was changed.
     */
    open func onMeRoleChanged(_ me: Me) {
        print("Conference listener `onMeRoleChanged` method not overridden")
        onParticipantRoleChanged(me, me.getRole())
    }

    /**
     * This method is called when the layout of the local participant is changed by either the application or
     * a [moderator](x-source-tag://ParticipantRole.MODERATOR).
     *
     * - Parameter me: The local participant whose layout was changed.
     */
    open func onMeLayoutChanged(_ me: Me) {
        print("Conference listener `onMeLayoutChanged` method not overridden")
        onParticipantLayoutChanged(me, me.getLayout())
    }

    /**
     * This method is called when the local participant receives a message from the application.
     *
     * - Parameter me: The local participant whose received the message.
     * - Parameter message: The text of the message.
     */
    open func onMeReceivedMessageFromApplication(_ me: Me, _ message: String) {
        print("Conference listener `onMeReceivedMessageFromApplication` method not overridden")
        onConferenceMessageReceived(Message(UUID().uuidString, me.getId(), me.context.getApplicationId(), Int64(Date().timeIntervalSince1970), message, false))
    }

    /**
     * This method is called when the local participant receives a message from a remote participant.
     *
     * - Parameter me: The local participant whose received the message.
     * - Parameter message: The text of the message.
     * - Parameter participant: The remote participant who sent the message.
     */
    open func onMeReceivedMessageFromParticipant(_ me: Me, _ message: String, _ participant: Participant) {
        print("Conference listener `onMeReceivedMessageFromParticipant` method not overridden")
        onConferenceMessageReceived(Message(UUID().uuidString, me.getId(), participant.getId(), Int64(Date().timeIntervalSince1970), message, false))
    }

}
