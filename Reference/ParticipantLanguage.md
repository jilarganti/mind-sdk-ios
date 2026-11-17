# `enumeration` ParticipantLanguage

ParticipantLanguage enumerates all available preferred languages for remote and local participants. The preferred
language of a participant is the code of a language that the participant speaks and prefers to hear from other
participants. If the local participant is a [moderator](ParticipantRole.md#moderator) than you can change the preferred
language of the local participant with [setLanguage](Me.md#setlanguagelanguage) method of [Me](Me.md) class and the
preferred language of any remote participant with [setLanguage](Participant.md#setlanguagelanguage) method of
[Participant](Participant.md) class.

```swift
let me = conference.getMe()
// Change the preferred language of the local participant to Spanish if we are permitted to do so
if me.getRole() == ParticipantRole.MODERATOR {
    me.setLanguage(ParticipantLanguage.ES)
}
```

## AF

Afrikaans language.

## AM

Amharic language.

## AR

Arabic language.

## AZ

Azerbaijani language.

## BE

Belarusian language.

## BG

Bulgarian language.

## BN

Bengali language.

## CA

Catalan language.

## CS

Czech language.

## DA

Danish language.

## DE

German language.

## EL

Greek language.

## EN

English language.

## ES

Spanish language.

## ET

Estonian language.

## FA

Persian language.

## FI

Finnish language.

## FR

French language.

## GL

Galician language.

## GU

Gujarati language.

## HA

Hausa language.

## HE

Hebrew language.

## HI

Hindi language.

## HR

Croatian language.

## HU

Hungarian language.

## HY

Armenian language.

## ID

Indonesian language.

## IS

Icelandic language.

## IT

Italian language.

## JA

Japanese language.

## JV

Javanese language.

## KA

Georgian language.

## KK

Kazakh language.

## KM

Khmer language.

## KN

Kannada language.

## KO

Korean language.

## LT

Lithuanian language.

## LV

Latvian language.

## MK

Macedonian language.

## ML

Malayalam language.

## MN

Mongolian language.

## MR

Marathi language.

## MS

Malay language.

## MY

Burmese language.

## NE

Nepali language.

## NL

Dutch language.

## NO

Norwegian language.

## PA

Punjabi language.

## PL

Polish language.

## PT

Portuguese language.

## RO

Romanian language.

## RU

Russian language.

## SD

Sindhi language.

## SK

Slovak language.

## SL

Slovenian language.

## SR

Serbian language.

## SV

Swedish language.

## SW

Swahili language.

## TE

Telugu language.

## TH

Thai language.

## TR

Turkish language.

## UK

Ukrainian language.

## UZ

Uzbek language.

## VI

Vietnamese language.

## ZH

Chinese language.
