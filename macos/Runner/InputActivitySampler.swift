import AppKit
import CoreGraphics

/// Reads the system-wide input event counters once a second, and at the
/// moment the front app changes, so that events can be credited to the app
/// that was in front when they happened. The samples queue up in memory
/// until Dart takes them in a batch; no message is sent per event or per
/// second.
///
/// The counters are `CGEventSource.counterForEventType(.hidSystemState,_:)`:
/// running totals of events by type, and nothing else. They cannot say which
/// key was pressed or where the mouse went, and reading them has shown no
/// permission prompt. This class must never gain an event tap or a global
/// monitor, which could.
///
/// Everything runs on the main run loop: the timer, the workspace
/// notification and the method channel, so there is no locking.
final class InputActivitySampler {
  /// About an hour of samples. When nobody takes them (tracking paused, for
  /// example), the oldest go first; the Dart side drops stale samples anyway.
  static let maxBufferedSamples = 4096

  private static let countedTypes: [(key: String, type: CGEventType)] = [
    ("k", .keyDown),
    ("l", .leftMouseDown),
    ("r", .rightMouseDown),
    ("o", .otherMouseDown),
    ("m", .mouseMoved),
    ("dl", .leftMouseDragged),
    ("dr", .rightMouseDragged),
    ("s", .scrollWheel),
  ]

  private var samples: [[String: Any]] = []
  private var frontPath: String?
  private var timer: Timer?
  private var lastSampleAt: Date?

  /// The longest time between two samples so far. App Nap could stretch the
  /// one-second timer; the Dart side drops spans above five seconds, so a
  /// stretched timer would silently lose input. Every new record is logged,
  /// so a hidden window's sampling cadence can be read from the log.
  private(set) var longestGap: TimeInterval = 0

  /// Starts the timer and the front-app observer.
  func start() {
    guard timer == nil else { return }
    frontPath = NSWorkspace.shared.frontmostApplication?.bundleURL?.path
    let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
      self?.takeSample()
    }
    timer.tolerance = 0.2
    RunLoop.main.add(timer, forMode: .common)
    self.timer = timer

    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(frontAppChanged),
      name: NSWorkspace.didActivateApplicationNotification, object: nil)
    takeSample()
  }

  func stop() {
    timer?.invalidate()
    timer = nil
    NSWorkspace.shared.notificationCenter.removeObserver(self)
  }

  deinit { stop() }

  /// Hands over the gathered samples, oldest first, and forgets them.
  func takeSamples() -> [[String: Any]] {
    let taken = samples
    samples.removeAll(keepingCapacity: true)
    return taken
  }

  /// A sample carries the app that was in front since the one before, so
  /// the sample at the switch itself still belongs to the app being left.
  @objc private func frontAppChanged(_ notification: Notification) {
    takeSample()
    let app =
      notification.userInfo?[NSWorkspace.applicationUserInfoKey]
      as? NSRunningApplication
    frontPath =
      app?.bundleURL?.path
      ?? NSWorkspace.shared.frontmostApplication?.bundleURL?.path
  }

  private func takeSample() {
    let now = Date()
    if let last = lastSampleAt {
      let gap = now.timeIntervalSince(last)
      if gap > longestGap {
        longestGap = gap
        NSLog("InputActivitySampler: %.2fs between samples", gap)
      }
    }
    lastSampleAt = now

    var sample: [String: Any] = [
      "t": Int(now.timeIntervalSince1970 * 1000)
    ]
    if let frontPath { sample["app"] = frontPath }
    // The polls only see a lock seconds later; the sample knows at once, so
    // a password typed just before unlocking is never counted.
    if isScreenLocked() { sample["lk"] = true }
    for (key, type) in Self.countedTypes {
      sample[key] = Int(
        CGEventSource.counterForEventType(.hidSystemState, eventType: type))
    }
    if samples.count >= Self.maxBufferedSamples {
      samples.removeFirst()
    }
    samples.append(sample)
  }

  /// Whether the login session's screen is locked, from the session
  /// dictionary, like SystemActivityChannel reads it.
  private func isScreenLocked() -> Bool {
    guard let session = CGSessionCopyCurrentDictionary() as? [String: Any]
    else {
      return false
    }
    return (session["CGSSessionScreenIsLocked"] as? NSNumber)?.boolValue
      ?? false
  }
}

#if canImport(FlutterMacOS)
  import FlutterMacOS

  /// Serves the sampler to Dart over the "brainrot/input_activity" channel;
  /// InputActivityService takes the samples after every tracker poll.
  final class InputActivityChannel: NSObject {
    private let sampler = InputActivitySampler()
    private let channel: FlutterMethodChannel

    init(messenger: FlutterBinaryMessenger) {
      channel = FlutterMethodChannel(
        name: "brainrot/input_activity", binaryMessenger: messenger)
      super.init()
      sampler.start()
      channel.setMethodCallHandler { [weak self] call, result in
        switch call.method {
        case "takeSamples":
          result(self?.sampler.takeSamples() ?? [])
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
  }
#endif
