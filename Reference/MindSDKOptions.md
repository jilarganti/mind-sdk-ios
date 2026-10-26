# `class` MindSDKOptions

MindSDKOptions class represents all available configuration options for Mind iOS SDK. The default initializer creates
an instance of MindSDKOptions class with the default values for all configuration options. If necessary, you can change
any default value before passing the instance to the static
[initialize](MindSDK.md#static-initializeoptions) method of [MindSDK](MindSDK.md) class:

```swift
@UIApplicationMain
class AppDelegate: UIResponder, UIApplicationDelegate {

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let options = MindSDKOptions()
        options.setUseVp9ForSendingVideo(true)
        MindSDK.initialize(options)
        return true
    }

}
```

Thread-Safety: all methods of MindSDKOptions class can be called on any thread.

## setUseVp9ForSendingVideo(useVp9ForSendingVideo)

Sets whether VP9 codec should be used for sending video or not. If `true` then any outgoing video will be encoded with
VP9 in SVC mode, otherwise — with VP8 in simulcast mode. The default value is `false`.

**Parameters:**

&nbsp;&nbsp;&nbsp;&nbsp;useVp9ForSendingVideo – Whether VP9 codec should be used for sending video or not.

## setAudioDevice(audioDevice)

Sets a custom audio device which should be used for recording and playing audio instead of the built-in one. The
built-in audio device is based on the Voice-Processing I/O audio unit of iOS: it provides hardware echo cancellation,
but it configures and activates `AVAudioSession` on its own, and iOS implicitly switches the session to the `voiceChat`
mode when the audio unit is created. If the application has to own the audio session (e.g. to keep the `default` mode
or Bluetooth A2DP output), it can pass its own implementation of `RTCAudioDevice` protocol of WebRTC. In this case the
SDK neither configures nor activates the audio session, and no echo cancellation is applied. The audio device is taken
into account only during the first initialization of the SDK. The default value is `nil`.

**Parameters:**

&nbsp;&nbsp;&nbsp;&nbsp;audioDevice – The custom audio device or `nil` to use the built-in one.
