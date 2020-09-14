# `class` MediaStreamVideoStatistics

MediaStreamVideoStatistics class is used for representing video statistics of a [media stream](MediaStream.md). The
statistics consists of instant and cumulative measures of the network connection which is currently used for
transmitting the video. If no video is transmitted at the moment or if the media stream does not have a video (at all
or yet), the values of the cumulative measures do not change and the values of the instant measures are reset to zeros,
otherwise the values of all measures are updated about once a second. You can always get the latest video statistics
for any media stream with a help of [getVideoStatistics](MediaStream.md#getvideostatistics) method:

```swift
// We assume that microphone and camera have been already acquired
let myStream = MindSDK.createMediaStream(microphone, camera)
me.setMediaStream(myStream)
let myStreamVideoStatistics = myStream.getVideoStatistics()

...

@IBOutlet var participantVideo: Video!

if let participant = conference.getParticipantById("<PARTICIPANT_ID>") {
    let participantStream = participant.getMediaStream()
    participantVideo.setMediaStream(participantStream)
    let participantStreamVideoStatistics = participantStream.getVideoStatistics()
}

...

@IBOutlet var conferenceVideo: Video!

let conferenceStream = conference.getMediaStream()
conferenceVideo.setMediaStream(conferenceStream)
let conferenceStreamVideoStatistics = conferenceStream.getVideoStatistics()
```

Thread-Safety: all methods of MediaStreamVideoStatistics class can be called on any thread.

## getTimestamp()

Returns the creation timestamp of the statistics. The creation timestamp of the statistics is the number of
milliseconds that have elapsed between 1 January 1970 00:00:00 UTC and the time at which the statistics was created.

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The creation timestamp of the statistics.

## getRtt()

Returns the instant round-trip time of the video transmission. The instant round-trip time of the video transmission is
an average sum of transmission delays (in milliseconds) of the network connection in both directions (from the Android
device to Mind API and vice versa) during the latest observed second.

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The instant round-trip time of the video transmission.

## getBitrate()

Returns the instant bitrate of the video transmission. The instant bitrate of the video transmission is a size (in
bits) of all video packets that have been transmitted over the network connection during the latest observed second.

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The instant bitrate of the video transmission.

## getDelay()

Returns the instant delay of the video transmission. The instant delay of the video transmission is an average number
of milliseconds that video frames have spent buffered locally (on the Android device) during the latest observed second
before (in case of sending a local media stream) or after (in case of receiving a remote media stream) being
transmitted over the network connection.

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The instant delay of the video transmission.

## getLosses()

Returns the instant loss rate of the video transmission. The instant loss rate of the video transmission is an
percentage (i.e. an integer between 0 and 100 inclusively) of video packets that have been sent over the network
connection during the latest observed second but have not been received (i.e. have been lost).

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The instant loss rate of the video transmission.

## getWidth()

Returns the instant frame width of the video transmission. The instant frame width of the video transmission is a width
(in pixels) of the last frame that have been successfully transmitted over the network connection during the latest
observed second.

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The instant frame width of the video transmission.

## getHeight()

Returns the instant frame height of the video transmission. The instant frame height of the video transmission is a
height (in pixels) of the last frame that have been successfully transmitted over the network connection during the
latest observed second.

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The instant frame height of the video transmission.

## getRate()

Returns the instant frame rate of the video transmission. The instant frame rate of the video transmission is a number
of video frames that have been successfully transmitted over the network connection during the latest observed second.

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The instant frame rate of the video transmission.

## getTotalDuration()

Returns the total duration of the video transmission. The total duration of the video transmission is a total number of
milliseconds during which the video has been (or should have been) transmitted over the network connection. It also
includes the [total duration of forced freezes during the video transmission](#gettotalfreezesduration).

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The total duration of the video transmission.

## getTotalRecoveryDuration()

Returns the total recovery duration of the video transmission. The total recovery duration of the video transmission is
a number of milliseconds that have been spent on recovering the network connection which is used for transmitting the
video.

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The total recovery duration of the video transmission.

## getTotalFreezesDuration()

Returns the total duration of forced freezes during the video transmission. The total duration of forced freezes during
the video transmission is a total number of milliseconds during which the video should have been transmitted but could
not because of network congestion or camera malfunction. It also includes the [total recovery duration of the video
transmission](#gettotalrecoveryduration).

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The total duration of forced freezes during the video transmission.

## getTransports()

Returns the list of all used transports for the video transmission. A transport for the video transmission is a string
which describes one of the network connections that have been used for transmitting the video over the network. The
string includes a protocol and network addresses of the client and the server. The list is sorted from the newest to
the oldest transport, thereby, the currently used transport is always in the beginning of the list.

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The list of all used transports for the video transmission.
