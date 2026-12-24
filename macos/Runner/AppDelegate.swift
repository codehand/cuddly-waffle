import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  private var finishedFlush = false

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return false  // Don't quit when window closes
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  /// Opening brainrot again from the Finder, Spotlight or the Dock brings
  /// the hidden window back.
  override func applicationShouldHandleReopen(
    _ sender: NSApplication, hasVisibleWindows: Bool
  ) -> Bool {
    if !hasVisibleWindows {
      AppBridge.shared.showMainWindow()
    }
    return true
  }

  /// Cmd+Q, logout and the menu bar's quit all pass through here: the open
  /// session is stored first, so no time is lost. The two-second cap means
  /// quitting never hangs, whatever state Dart is in.
  override func applicationShouldTerminate(
    _ sender: NSApplication
  ) -> NSApplication.TerminateReply {
    guard !finishedFlush, let flush = AppBridge.shared.requestFlush else {
      return .terminateNow
    }
    finishedFlush = true

    var replied = false
    let proceed = {
      if !replied {
        replied = true
        sender.reply(toApplicationShouldTerminate: true)
      }
    }
    flush(proceed)
    DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: proceed)
    return .terminateLater
  }
}
