import Foundation

/// Ends the process when the rest of quitting does not come to an end.
///
/// Once everything is stored, AppKit goes on to the notification that the
/// app will terminate. There the Flutter engine shuts down and waits for
/// every Dart isolate, and an isolate that is held inside a system call
/// cannot be stopped. That happens: the Volume tab looks into folders that
/// macOS guards with a question to the owner (firstLook in
/// lib/services/volume_service.dart), and that look stays in `opendir`
/// until somebody answers. The app then never ended, with its data long
/// stored, and had to be killed.
///
/// So whoever lets the app end starts this clock first, and only then:
/// nothing is stored after that point, so nothing can be lost by it.
enum QuitDeadline {
  /// How long the rest of quitting may take. It takes a fraction of a second
  /// when nothing holds it up.
  static let seconds: TimeInterval = 3

  private static let lock = NSLock()
  private static var isRunning = false

  /// Starts the clock; a second call changes nothing. [end] is what happens
  /// when the time is up, for the check in test/tools.
  ///
  /// Not on the main queue: the main thread is the one that hangs. And
  /// `_exit` instead of `exit`, which would run what the app registered for
  /// its end on this thread, while the main thread is in the middle of the
  /// same.
  static func start(
    after seconds: TimeInterval = seconds,
    end: @escaping () -> Void = { _exit(0) }
  ) {
    lock.lock()
    let isFirst = !isRunning
    isRunning = true
    lock.unlock()
    if !isFirst { return }
    DispatchQueue.global(qos: .userInitiated).asyncAfter(
      deadline: .now() + seconds, execute: end)
    // The app keeps its records in the defaults, which pass them on to the
    // system a moment after they are set. An end by this clock would not
    // wait for that, so it is waited for here, with the clock running in
    // case this waits too long.
    UserDefaults.standard.synchronize()
  }
}
