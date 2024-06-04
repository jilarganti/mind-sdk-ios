# `class` SessionOptions

SessionOptions class represents a set of configuration options for a [participation session](Session.md). The default
constructor creates an instance of SessionOptions class with the default values for all configuration options. If
necessary, you can change any default value before passing the instance to the static
[join](MindSDK.md#static-joinuri-token-options) method of [MindSDK](MindSDK.md) class:

```swift
let conferenceURI = "https://api.mind.com/<APPLICATION_ID>/<CONFERENCE_ID>"
let participantToken = "<PARTICIPANT_TOKEN>"
let options = SessionOptions()
MindSDK.join(conferenceURI, participantToken, options).then({ session in
    ...
})
```

Thread-Safety: all methods of MindSDK class can be called on the main thread only.

## setUseVp9ForSendingVideo(useVp9ForSendingVideo)

Sets whether VP9 codec should be used for sending video or not. If `true` and if the browser supports VP9 in SVC mode
(i.e. if we are running in a browser which is based on Chromium of version >= 111) then any outgoing video will be
encoded with VP9 in SVC mode, otherwise — with VP8/H.264 in simulcast mode. The default value is `false`.

**Parameters:**

&nbsp;&nbsp;&nbsp;&nbsp;useVp9ForSendingVideo – Whether VP9 codec should be used for sending video or not.
