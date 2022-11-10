# `class` Session

Session class is used for representing a participation session of the [local participant](Me.md). You can get a
representation of the participation session only as a result of [joining](MindSDK.md#static-join2uri-token-listener) a
conference on behalf of one of the participants. It stays valid till you leave the conference in one of three ways:
[exit the conference at your own will](MindSDK.md#static-exit2session), [being expelled from the
conference](SessionListener.md#onmeexpelledme) or [witness the end of the
conference](SessionListener.md#onconferenceendedconference). Session class contains methods for getting the
[conference](Session.md#getconference) and [session statistics](Session.md#getstatistics):

```swift
let conferenceURI = "https://api.mind.com/<APPLICATION_ID>/<CONFERENCE_ID>"
let participantToken = "<PARTICIPANT_TOKEN>"
let sessionListener = SessionListener()
MindSDK.join2(conferenceURI, participantToken, sessionListener).then({ session in
    let conference = session.getConference()
    let sessionStatistics = session.getStatistics()
})
```

## getConference()

Returns the [conference](Conference.md).

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The conference.

## getStatistics()

Returns the latest [statistics](SessionStatistics.md) of the session. The statistics consists of instant measures of
the underlying network connection of the session.

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The latest statistics of the session
