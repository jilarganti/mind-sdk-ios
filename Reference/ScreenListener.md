# `interface` ScreenListener

ScreenListener [can be used](Screen.md#setlistenerlistener) for getting notifications of all events related to the
[Screen](Session.md). For example, if the screen has been acquired and the user opened the "Control Center" and taped
the flashing "Screen Broadcasting/Record" button, then [onScreenReleasedForcibly](#onscreenreleasedforciblyscreen)
method of the listener would be called.

Thread-Safety: all methods of ScreenListener class are always called on the main thread.

## onScreenReleasedForcibly(screen)

This method is called when the acquired screen is released forcibly. This would happen if the user opened the "Control
Center" and taped the flashing "Screen Broadcasting/Record" button.

**Parameters:**

&nbsp;&nbsp;&nbsp;&nbsp;screen – The screen which was released forcibly.
