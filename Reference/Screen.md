# `class` Screen

The `Screen` class represents the screen of an iOS device. It can be used for producing a video with the content of the
entire screen. The `Screen` class implements the [MediaStreamVideoSupplier](MediaStreamVideoSupplier.md) protocol, so
it can be used as a source of video for a local [MediaStream](MediaStream.md). Each iOS device has a single screen,
that's why there is only one instance of the `Screen` class which can be got with the
[getScreen](DeviceRegistry.md#static-getscreen) method of the [DeviceRegistry](DeviceRegistry.md) class.

The `Screen` class can't access the device screen directly because iOS applications operate within a sandbox that
restricts access to content outside their own rendering context. That's why any application that wants to capture the
screen with the `Screen` class must also set up the [screen extension](x-source-tag://ScreenExtension) that will
capture raw video frames and push them across a shared
[App Group](https://developer.apple.com/documentation/Xcode/configuring-app-groups) to the only instance of the `Screen`
class. The identifier of that App Group must be specified with the `MindSDKAppGroup` key in the information property
list (in the `Info.plist` file) of any application target which uses the `Screen` class.

```swift
let deviceRegistry = MindSDK.getDeviceRegistry()
let screen = deviceRegistry.getScreen()
screen.setMaxResolution(1080, 2400)
screen.setMaxFps(5)
screen.setMaxBitrate(5000000)
let mySecondaryStream = MindSDK.createMediaStream(nil, screen)
me.setSecondaryMediaStream(mySecondaryStream)
screen.acquire().catch({ error in
    print("Screen can't be acquired: \(error)")
})
```

Thread-Safety: all methods of Screen class can be called on the main thread only. Calling these methods on another
thread will result in an `Error` or undefined behavior.

## setMaxResolution(maxWidth, maxHeight)

Sets the maximum resolution of the screen. The maximum resolution of the screen is width and height which the screen
video can't exceed. The maximum resolution can be changed at any moment regardless whether the screen is acquired or
not.

**Parameters:**

&nbsp;&nbsp;&nbsp;&nbsp;maxWidth – The maximum width of the screen.  
&nbsp;&nbsp;&nbsp;&nbsp;maxHeight – The maximum height of the screen.

## setMaxFps(maxFps)

Sets the maximum frame rate of the screen. The maximum frame rate of the screen is a rate which the screen video can't
exceed. The maximum frame rate can be changed at any moment regardless whether the screen is acquired or not.

**Parameters:**

&nbsp;&nbsp;&nbsp;&nbsp;maxFps – The maximum frame rate of the screen.

## setMaxBitrate(bitrate)

Sets the maximum bitrate of the screen. The maximum bitrate of the screen is a number of bits which each second of
video from the screen should not exceed while being transmitting over the network. The maximum bitrate can be changed
at any moment regardless whether the screen is acquired or not.

**Parameters:**

&nbsp;&nbsp;&nbsp;&nbsp;maxBitrate – The maximum bitrate of the screen.

## setListener(listener)

Sets the listener which should be notified of all events related to the screen. The listener can be changed at any
moment regardless whether the screen is acquired or not.

**Parameters:**

&nbsp;&nbsp;&nbsp;&nbsp;listener – The listener which should be notified of all events related to the screen.

## setScreenExtensionBundleId(screenExtensionBundleId)

Sets the screen extension bundle ID. The screen extension bundle ID is the bundle ID of the
[screen extension](ScreenExtension.md) that will be used for screen capturing. The screen extension ID can be changed
only if the screen is not acquired.

**Parameters:**

&nbsp;&nbsp;&nbsp;&nbsp;screenExtensionBundleId – The screen extension bundle ID.

## setMaxCapturingConfirmationTimeout(maxCapturingConfirmationTimeout)

Sets the maximum capturing confirmation timeout. The maximum capturing confirmation timeout is the maximum number of
seconds that [acquire](#acquire) method can wait before concluding that the user dismissed screen capturing. The
maximum capturing confirmation timeout can be changed only if the screen is not acquired.

**Parameters:**

&nbsp;&nbsp;&nbsp;&nbsp;maxCapturingConfirmationTimeout – The maximum capturing confirmation timeout.

## acquire()

Starts screen capturing. This is an asynchronous operation which assumes prompting the user to confirm screen capturing
and distributing the video with the content of the screen among all [consumers](MediaStream.md). This method returns a
`Promise` which resolves with no value (if the screen capturing starts successfully) or rejects with an `Error` (if the
user dismissed screen capturing). If the screen capturing has been already started, this method returns already
resolved `Promise`.

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The promise that either resolves with no value or rejects with an `Error`.

## release()

Stops screen capturing. This is a synchronous operation which assumes revoking previously distributed screen's video.
The stopping is idempotent: the method does nothing if the screen is not acquired, but it would fail if it was called
in the middle of acquisition.
