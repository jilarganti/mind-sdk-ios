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
     * Afrikaans language.
     *
     * - Tag: ParticipantLanguage.AF
     */
    case AF = "af"

    /**
     * Amharic language.
     *
     * - Tag: ParticipantLanguage.AM
     */
    case AM = "am"

    /**
     * Arabic language.
     *
     * - Tag: ParticipantLanguage.AR
     */
    case AR = "ar"

    /**
     * Azerbaijani language.
     *
     * - Tag: ParticipantLanguage.AZ
     */
    case AZ = "az"

    /**
     * Belarusian language.
     *
     * - Tag: ParticipantLanguage.BE
     */
    case BE = "be"

    /**
     * Bulgarian language.
     *
     * - Tag: ParticipantLanguage.BG
     */
    case BG = "bg"

    /**
     * Bengali language.
     *
     * - Tag: ParticipantLanguage.BN
     */
    case BN = "bn"

    /**
     * Catalan language.
     *
     * - Tag: ParticipantLanguage.CA
     */
    case CA = "ca"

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
     * Greek language.
     *
     * - Tag: ParticipantLanguage.EL
     */
    case EL = "el"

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
     * Estonian language.
     *
     * - Tag: ParticipantLanguage.ET
     */
    case ET = "et"

    /**
     * Persian language.
     *
     * - Tag: ParticipantLanguage.FA
     */
    case FA = "fa"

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
     * Galician language.
     *
     * - Tag: ParticipantLanguage.GL
     */
    case GL = "gl"

    /**
     * Gujarati language.
     *
     * - Tag: ParticipantLanguage.GU
     */
    case GU = "gu"

    /**
     * Hausa language.
     *
     * - Tag: ParticipantLanguage.HA
     */
    case HA = "ha"

    /**
     * Hebrew language.
     *
     * - Tag: ParticipantLanguage.HE
     */
    case HE = "he"

    /**
     * Hindi language.
     *
     * - Tag: ParticipantLanguage.HI
     */
    case HI = "hi"

    /**
     * Croatian language.
     *
     * - Tag: ParticipantLanguage.HR
     */
    case HR = "hr"

    /**
     * Hungarian language.
     *
     * - Tag: ParticipantLanguage.HU
     */
    case HU = "hu"

    /**
     * Armenian language.
     *
     * - Tag: ParticipantLanguage.HY
     */
    case HY = "hy"

    /**
     * Indonesian language.
     *
     * - Tag: ParticipantLanguage.ID
     */
    case ID = "id"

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
     * Javanese language.
     *
     * - Tag: ParticipantLanguage.JV
     */
    case JV = "jv"

    /**
     * Georgian language.
     *
     * - Tag: ParticipantLanguage.KA
     */
    case KA = "ka"

    /**
     * Kazakh language.
     *
     * - Tag: ParticipantLanguage.KK
     */
    case KK = "kk"

    /**
     * Khmer language.
     *
     * - Tag: ParticipantLanguage.KM
     */
    case KM = "km"

    /**
     * Kannada language.
     *
     * - Tag: ParticipantLanguage.KN
     */
    case KN = "kn"

    /**
     * Korean language.
     *
     * - Tag: ParticipantLanguage.KO
     */
    case KO = "ko"

    /**
     * Lithuanian language.
     *
     * - Tag: ParticipantLanguage.LT
     */
    case LT = "lt"

    /**
     * Latvian language.
     *
     * - Tag: ParticipantLanguage.LV
     */
    case LV = "lv"

    /**
     * Macedonian language.
     *
     * - Tag: ParticipantLanguage.MK
     */
    case MK = "mk"

    /**
     * Malayalam language.
     *
     * - Tag: ParticipantLanguage.ML
     */
    case ML = "ml"

    /**
     * Mongolian language.
     *
     * - Tag: ParticipantLanguage.MN
     */
    case MN = "mn"

    /**
     * Marathi language.
     *
     * - Tag: ParticipantLanguage.MR
     */
    case MR = "mr"

    /**
     * Malay language.
     *
     * - Tag: ParticipantLanguage.MS
     */
    case MS = "ms"

    /**
     * Burmese language.
     *
     * - Tag: ParticipantLanguage.MY
     */
    case MY = "my"

    /**
     * Nepali language.
     *
     * - Tag: ParticipantLanguage.NE
     */
    case NE = "ne"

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
     * Punjabi language.
     *
     * - Tag: ParticipantLanguage.PA
     */
    case PA = "pa"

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
     * Sindhi language.
     *
     * - Tag: ParticipantLanguage.SD
     */
    case SD = "sd"

    /**
     * Slovak language.
     *
     * - Tag: ParticipantLanguage.SK
     */
    case SK = "sk"

    /**
     * Slovenian language.
     *
     * - Tag: ParticipantLanguage.SL
     */
    case SL = "sl"

    /**
     * Serbian language.
     *
     * - Tag: ParticipantLanguage.SR
     */
    case SR = "sr"

    /**
     * Swedish language.
     *
     * - Tag: ParticipantLanguage.SV
     */
    case SV = "sv"

    /**
     * Swahili language.
     *
     * - Tag: ParticipantLanguage.SW
     */
    case SW = "sw"

    /**
     * Telugu language.
     *
     * - Tag: ParticipantLanguage.TE
     */
    case TE = "te"

    /**
     * Thai language.
     *
     * - Tag: ParticipantLanguage.TH
     */
    case TH = "th"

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
     * Uzbek language.
     *
     * - Tag: ParticipantLanguage.UZ
     */
    case UZ = "uz"

    /**
     * Vietnamese language.
     *
     * - Tag: ParticipantLanguage.VI
     */
    case VI = "vi"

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
