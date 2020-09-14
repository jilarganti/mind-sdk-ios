# `class` Camera

Camera class is used for representing all cameras of the iOS device. iOS doesn't allow capturing multiple cameras
simultaneously, that's why Mind iOS SDK represents all cameras with a single [multi-facing](#setfacing) instance of
Camera class that can be got with [getCamera](MindSDK.md#static-getcamera) method of [MindSDK](MindSDK.md) class.
Camera class implements [MediaStreamVideoSupplier](MediaStreamVideoSupplier.md) interface, so it can be used as a
source of video for local [MediaStream](MediaStream.md).

```swift
let camera = MindSDK.getCamera()
camera.set(width: 1280, height: 720)
camera.set(fps: 25)
camera.set(facing: .front)
let myStream = MindSDK.createMediaStream(nil, camera)
me.setMediaStream(myStream)
camera.acquire().catch({ error in
    print("Camera can't be acquired: \(error)")
})
```

Thread-Safety: all methods of Camera class can be called on the main thread only. Calling these methods on another
thread will result in an `Error` or undefined behavior.
 
## set(facing)

Sets the facing (i.e. the actual camera device) which the camera should use for capturing video. The facing can be set
at any moment regardless whether the camera is acquired or not.

**Parameters:**

&nbsp;&nbsp;&nbsp;&nbsp;facing – The facing which the camera should use for capturing video.

## set(width, height)

Sets resolution which the camera should use for capturing video. The resolution can be set at any moment regardless
whether the camera is acquired or not.

**Parameters:**

&nbsp;&nbsp;&nbsp;&nbsp;width – The width which the camera should use for capturing video.  
&nbsp;&nbsp;&nbsp;&nbsp;height – which the camera should use for capturing video.

## set(fps)

Sets frame rate which the camera should use for capturing video. The frame rate can be set at any moment regardless
whether the camera is acquired or not.

**Parameters:**

&nbsp;&nbsp;&nbsp;&nbsp;fps – The frame rate which the camera should use for capturing video.

## acquire()

Starts camera capturing. This is an asynchronous operation which assumes acquiring the underlying camera device and
distributing camera's video among all [consumers](MediaStream.md). This method returns a `Promise` which resolves with
no value (if the camera capturing starts successfully) or rejects with an `Error` (if there is no permission to access
the camera or if the camera was unplugged). If the camera capturing has been already started, this method returns
already resolved `Promise`.

**Returns:**

&nbsp;&nbsp;&nbsp;&nbsp;The promise that either resolves with no value or rejects with an `Error`.

## release()

Stops camera capturing. This is a synchronous operation which assumes revoking the previously distributed camera's
video and releasing the underlying camera device. The stopping is idempotent: the method does nothing if the camera is
not acquired.
