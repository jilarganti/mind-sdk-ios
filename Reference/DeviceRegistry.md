# `class` DeviceRegistry

DeviceRegistry class provides access to all audio and video peripherals of the iOS device. It contains methods for
getting the [camera](#getcamera), the [microphone](#getmicrophone), and the [screen](#static-getscreen)
object (for screen sharing).

Thread-Safety: all methods of DeviceRegistry class can be called on the main thread only. Calling these methods on
another thread will result in an `Error` or undefined behavior.

## getMicrophone()

Returns the [microphone](Microphone.md) of the iOS device.

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The microphone of the iOS device.

## getCamera()

Returns the [camera](Camera.md) of the iOS device.

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The camera of the iOS device.

## getScreen()

Returns the [screen](Screen.md) of the iOS device.

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The screen of the iOS device.
