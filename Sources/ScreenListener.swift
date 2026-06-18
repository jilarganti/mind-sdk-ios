/**
 * ***
 * ScreenListener [can be used](x-source-tag://Screen.setListener) for getting notifications of all events related to
 * the [Screen](x-source-tag://Session). For example, if the screen has been acquired and the user opened the "Control
 * Center" and taped the flashing "Screen Broadcasting/Record" button, then
 * [onScreenReleasedForcibly](x-source-tag://ScreenListener.onScreenReleasedForcibly) method of the listener would be
 * called.
 *
 * Thread-Safety: all methods of ScreenListener class are always called on the main thread.
 *
 * - Tag: ScreenListener
 */
public protocol ScreenListener {

    /**
     * This method is called when the acquired screen is released forcibly. This would happen if the user opened the
     * "Control Center" and taped the flashing "Screen Broadcasting/Record" button.
     *
     * - Parameter screen: The screen which was released forcibly.
     *
     * - Tag: ScreenListener.onScreenReleasedForcibly
     */
    func onScreenReleasedForcibly(_ screen: Screen)

}
