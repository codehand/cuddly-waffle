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
  /// session is stored first, so no time is lost. Dart has two seconds for
  /// that; then quitting goes on without its answer.
  ///
  /// That cap only ends the wait for Dart. What comes after it can hang as
  /// well: once this method has said yes, AppKit posts that the app will
  /// terminate, the Flutter engine shuts down and waits for every Dart
  /// isolate, and one that is held in a system call keeps it waiting for
  /// good. The app once stayed until it was killed, with its data long
  /// stored. So wherever this method lets the app end, QuitDeadline starts,
  /// which ends the process a few seconds later; and never earlier than
  /// that, because until then Dart may still be storing.
  ///
  /// Storing and that clock take seconds, and in them the five seconds of
  /// the panel's third button could run out. Whoever quits wants the screen
  /// to stay on, so ScreenOff is told before anything else.
  override func applicationShouldTerminate(
    _ sender: NSApplication
  ) -> NSApplication.TerminateReply {
    ScreenOff.stayOnForQuitting()
    OneInstanceAtStart.stopAnswering()
    guard !finishedFlush, let flush = AppBridge.shared.requestFlush else {
      QuitDeadline.start()
      return .terminateNow
    }
    finishedFlush = true

    var replied = false
    let proceed = {
      if !replied {
        replied = true
        // Before the answer: AppKit may go on to the end from inside it.
        QuitDeadline.start()
        sender.reply(toApplicationShouldTerminate: true)
      }
    }
    flush(proceed)
    DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: proceed)
    return .terminateLater
  }
}
