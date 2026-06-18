# `class` ScreenExtension

The `ScreenExtension` class helps the [Screen](Screen.md) class capture the content of the screen of the iOS device.
The `Screen` class can't access the device screen directly because iOS applications operate within a sandbox that
restricts access to content outside their own rendering context. That's why to enable screen capturing with the `Screen`
class, you must set the `ScreenExtension` class as the
[principal class](https://developer.apple.com/documentation/BundleResources/Information-Property-List/NSExtension/NSExtensionPrincipalClass)
for a [Broadcast Upload Extension](https://developer.apple.com/documentation/technologyoverviews/app-extensions) target
of your XCode project. The `ScreenExtension` class will capture raw video frames and push them across a shared [App
Group](https://developer.apple.com/documentation/Xcode/configuring-app-groups) to the `Screen` class. The identifier of
that App Group must be specified with the `MindSDKAppGroup` key in the information property list (in the `Info.plist`
file) of the extension target.
