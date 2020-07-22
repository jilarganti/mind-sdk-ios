/**
 * ***
 * ConferenceLayout enumerates all available layouts for arranging videos in
 * [conference media stream](x-source-tag://Conference.getMediaStream). The layout of conference media stream for the
 * local participant can be changed with [setLayout](x-source-tag://Me.setLayout) method of [Me](x-source-tag://Me)
 * class. If the local participant is a [moderator](x-source-tag://ParticipantRole.MODERATOR) than you also can change
 * the layout of conference media stream for any remote participants with
 * [setLayout](x-source-tag://Participant.setLayout) method of [Participant](x-source-tag://Participant) class.
 *
 * ```
 * let video = Video(frame: CGRect(x: 0, y: 0, width: 320, height: 180))
 * video.setMediaStream(conference.getMediaStream())
 * addSubview(video)
 * // Make the `video` play the conference media stream in SELECTOR layout
 * me.setLayout(ConferenceLayout.SELECTOR)
 * ```
 *
 * - Tag: ConferenceLayout
 */
public enum ConferenceLayout: String {

    /**
     * The `MOSAIC` layout assumes displaying videos of all participants at the same time: the area is divided into
     * equal rectangular areas, each of which is given for video of one of the participants.
     *
     * - Tag: ConferenceLayout.MOSAIC
     */
    case MOSAIC = "mosaic"

    /**
     * The `SELECTOR` layout assumes displaying video of only one participant at any moment—the one who currently is
     * the loudest.
     *
     * - Tag: ConferenceLayout.SELECTOR
     */
    case SELECTOR = "selector"

    static func fromString(_ string: String) -> ConferenceLayout {
        return ConferenceLayout(rawValue: string)!
    }

}
