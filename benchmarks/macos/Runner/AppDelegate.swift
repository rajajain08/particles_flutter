import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  // Held for the life of the app: tells the system that this process is
  // doing time-critical work for the user, so it is not napped, its timers
  // are not coalesced and its threads are not moved to the slow cores when
  // its window is covered or the screen is locked. Without it a run on an
  // unattended machine measures the throttle instead of the scenes.
  private var activity: NSObjectProtocol?

  override func applicationDidFinishLaunching(_ notification: Notification) {
    activity = ProcessInfo.processInfo.beginActivity(
      options: [.userInitiated, .latencyCritical, .idleDisplaySleepDisabled],
      reason: "Measuring frame times")
    super.applicationDidFinishLaunching(notification)
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
