# `enumeration` ParticipantRole

ParticipantRole enumerates all available roles that can be assigned to participants. The role defines a set of
permissions which the assignee is granted. If the local participant is a [moderator](#moderator) than you can change
the role of the local participant with [setRole](Me.md#setrolerole) and the role of any remote participants with
[setRole](Participant.md#setrolerole) method of [Participant](Participant.md) class.

```swift
let me = conference.getMe()
// Turn all remote participants into SPEAKERs if we are permitted to do so
if me.getRole() == ParticipantRole.MODERATOR {
    for participant in conference.getParticipants() {
        participant.setRole(ParticipantRole.SPEAKER)
    }
}
```

## ATTENDEE

The `ATTENDEE` can join and leave the conference, can change his own name, can send and receive messages, can choose
layout for receiving conference media stream, can receive media streams (of the conference and other participants),
finally it can stream primary and secondary media streams, but neither of them is mixed into conference media stream
and recording.

## SPEAKER

The `SPEAKER` can do everything the [ATTENDEE](#attendee) can, and also its primary media stream is mixed into
conference media stream and recording.

## PRESENTER

The `PRESENTER` can do everything the [SPEAKER](#speaker) can, and also its secondary media stream is mixed into
conference media stream and recording.

## MODERATOR

The `MODERATOR` can do everything the [PRESENTER](#presenter) can, and also it can change the name of the conference,
can change name, role and layout of any participant, and finally it can start/stop and download recording of the
conference.
