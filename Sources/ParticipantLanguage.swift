/**
 * ***
 * ParticipantLanguage enumerates all available preferred languages for remote and local participants. The preferred
 * language of a participant is the code of a language that the participant speaks and prefers to hear from other
 * participants. If the local participant is a [moderator](x-source-tag://ParticipantRole.MODERATOR) than you can
 * change the preferred language of the local participant with [setLanguage](x-source-tag://Me.setLanguage) method of
 * [Me](x-source-tag://Me) class and the preferred language of any remote participant with
 * [setLanguage](x-source-tag://Participant.setLanguage) method of [Participant](x-source-tag://Participant) class.
 *
 * ```
 * let me = conference.getMe()
 * // Change the preferred language of the local participant to Spanish if we are permitted to do so
 * if me.getRole() == ParticipantRole.MODERATOR {
 *     me.setLanguage(ParticipantLanguage.ES)
 * }
 * ```
 *
 * - Tag: ParticipantLanguage
 */
public enum ParticipantLanguage: String, CustomStringConvertible {

    /**
     * Arabic language.
     *
     * - Tag: ParticipantLanguage.AR
     */
    case AR = "ar"

    /**
     * Czech language.
     *
     * - Tag: ParticipantLanguage.CS
     */
    case CS = "cs"

    /**
     * Danish language.
     *
     * - Tag: ParticipantLanguage.DA
     */
    case DA = "da"

    /**
     * German language.
     *
     * - Tag: ParticipantLanguage.DE
     */
    case DE = "de"

    /**
     * English language.
     *
     * - Tag: ParticipantLanguage.EN
     */
    case EN = "en"

    /**
     * Spanish language.
     *
     * - Tag: ParticipantLanguage.ES
     */
    case ES = "es"

    /**
     * Finnish language.
     *
     * - Tag: ParticipantLanguage.FI
     */
    case FI = "fi"

    /**
     * French language.
     *
     * - Tag: ParticipantLanguage.FR
     */
    case FR = "fr"

    /**
     * Hindi language.
     *
     * - Tag: ParticipantLanguage.HI
     */
    case HI = "hi"

    /**
     * Hungarian language.
     *
     * - Tag: ParticipantLanguage.HU
     */
    case HU = "hu"

    /**
     * Icelandic language.
     *
     * - Tag: ParticipantLanguage.IS
     */
    case IS = "is"

    /**
     * Italian language.
     *
     * - Tag: ParticipantLanguage.IT
     */
    case IT = "it"

    /**
     * Japanese language.
     *
     * - Tag: ParticipantLanguage.JA
     */
    case JA = "ja"

    /**
     * Korean language.
     *
     * - Tag: ParticipantLanguage.KO
     */
    case KO = "ko"

    /**
     * Dutch language.
     *
     * - Tag: ParticipantLanguage.NL
     */
    case NL = "nl"

    /**
     * Norwegian language.
     *
     * - Tag: ParticipantLanguage.NO
     */
    case NO = "no"

    /**
     * Polish language.
     *
     * - Tag: ParticipantLanguage.PL
     */
    case PL = "pl"

    /**
     * Portuguese language.
     *
     * - Tag: ParticipantLanguage.PT
     */
    case PT = "pt"

    /**
     * Romanian language.
     *
     * - Tag: ParticipantLanguage.RO
     */
    case RO = "ro"

    /**
     * Russian language.
     *
     * - Tag: ParticipantLanguage.RU
     */
    case RU = "ru"

    /**
     * Swedish language.
     *
     * - Tag: ParticipantLanguage.SV
     */
    case SV = "sv"

    /**
     * Turkish language.
     *
     * - Tag: ParticipantLanguage.TR
     */
    case TR = "tr"

    /**
     * Ukrainian language.
     *
     * - Tag: ParticipantLanguage.UK
     */
    case UK = "uk"

    /**
     * Chinese language.
     *
     * - Tag: ParticipantLanguage.ZH
     */
    case ZH = "zh"

    static func fromString(_ string: String) -> ParticipantLanguage {
        return ParticipantLanguage(rawValue: string)!
    }

    public var description: String {
        return rawValue
    }

}
