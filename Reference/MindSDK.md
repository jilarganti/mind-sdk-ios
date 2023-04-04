# `class` MindSDK

MindSDK class is the entry point of Mind iOS SDK. It contains static methods for
[joining](#static-join2uri-token-listener) and [leaving](#static-exit2session) conferences, for getting
[camera](#static-getcamera) and [microphone](#static-getmicrophone), and for
[creating local media streams](#static-createmediastreamaudiosupplier-videosupplier). But before you can do all this,
the SDK should be initialized:

```swift
@UIApplicationMain
class AppDelegate: UIResponder, UIApplicationDelegate {

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let options = MindSDKOptions()
        MindSDK.initialize(options)
        return true
    }

}
```

Thread-Safety: all methods of MindSDK class can be called on the main thread only. Calling these methods on another
thread will result in an `Error` or undefined behavior.

## `static` initialize(options)

Initializes Mind iOS SDK with the specified [configuration options](MindSDKOptions.md). The initialization should be
completed only once before calling any other method of the MindSDK class.

**Parameters:**

&nbsp;&nbsp;&nbsp;&nbsp;options – The configuration options for Mind iOS SDK.

## `static` getMicrophone()

Returns the [microphone](Microphone.md) of the iOS device.

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The microphone of the iOS device.

## `static` getCamera()

Returns the [camera](Camera.md) of the iOS device.

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The camera of the iOS device.

## `static` createMediaStream(audioSupplier, videoSupplier)

Creates [local media stream](MediaStream.md) with audio and video from the specified suppliers. The `nil` value can be
passed instead of one of the suppliers to create audio-only or video-only media stream. Even if audio/video supplier
wasn't `nil` it doesn't mean that the result media stream would automatically contain audio/video, e.g.
[Microphone](Microphone.md) (as a supplier of audio) and [Camera](Camera.md) (as a supplier of video) supply no audio
and no video, respectively, till they are acquired, and after they were released.

**Parameters:**

&nbsp;&nbsp;&nbsp;&nbsp;audioSupplier – The audio supplier or `nil` to create video-only media stream.  
&nbsp;&nbsp;&nbsp;&nbsp;videoSupplier – The video supplier or `nil` to create audio-only media stream.

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The created media stream.

## `static` join2(uri, token, listener)

Establishes a participation session (aka joins the conference) on behalf of the participant with the specified token.
The third argument is a listener which will be notified about all the changes in the conference. The establishment is
an asynchronous operation, that's why this method returns a `Promise` that either resolves with a
[participation session](Session.md) (if the operation succeeded) or rejects with an `Error` (if the operation failed).

**Parameters:**

&nbsp;&nbsp;&nbsp;&nbsp;uri – The URI of the conference.  
&nbsp;&nbsp;&nbsp;&nbsp;token – The token of the participant on behalf of whom we are joining the conference.  
&nbsp;&nbsp;&nbsp;&nbsp;listener – The listener that should notifications about all the changes in the conference.

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The promise that either resolves with a participation session or rejects with an `Error`.

## `static` exit2(session)

Terminates an [established participation session](#static-join2uri-token-listener) (aka leaves the conference). The
termination is an idempotent synchronous operation. The session object itself and all other objects related to the
session are not functional after the leaving.

**Parameters:**

&nbsp;&nbsp;&nbsp;&nbsp;session – The participation session which should be terminated.
