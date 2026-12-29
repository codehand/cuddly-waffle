import Cocoa
import FlutterMacOS
import IOKit.pwr_mgt

class MainFlutterWindow: NSWindow {
  private var systemActivity: SystemActivityChannel?
  private var inputActivity: InputActivityChannel?
  private var statusItem: StatusItemController?
  private var backgroundApps: BackgroundAppsChannel?
  private var language: LanguageChannel?

  override func awakeFromNib() {
    // Before anything touches the data.
    OneInstanceAtStart.run()
    // Before Flutter: Dart takes an empty store for a new installation.
    DataMoveAtStart.run()

    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    systemActivity = SystemActivityChannel(
      messenger: flutterViewController.engine.binaryMessenger)
    inputActivity = InputActivityChannel(
      messenger: flutterViewController.engine.binaryMessenger)
    statusItem = StatusItemController(
      messenger: flutterViewController.engine.binaryMessenger)
    backgroundApps = BackgroundAppsChannel(
      messenger: flutterViewController.engine.binaryMessenger)
    language = LanguageChannel(
      messenger: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }

  /// AppKit puts the window buttons back in their standard place whenever it
  /// lays out the title bar (resize, key window changes, leaving full
  /// screen), so they are placed again after every layout pass.
  override func layoutIfNeeded() {
    super.layoutIfNeeded()
    TrafficLights.centreInHeader(of: self)
  }
}

/// Places the close, minimise and zoom buttons inside the header that Flutter
/// draws, instead of in a separate title bar above it.
enum TrafficLights {
  /// Keep both in step with ShellHeader in lib/ui/shell_header.dart.
  static let headerHeight: CGFloat = 60
  static let leadingInset: CGFloat = 16

  static func centreInHeader(of window: NSWindow) {
    // Only once window_manager has hidden the title bar. In full screen the
    // system slides the buttons in with the menu bar and owns their place.
    guard window.styleMask.contains(.fullSizeContentView),
      !window.styleMask.contains(.fullScreen),
      let close = window.standardWindowButton(.closeButton),
      let minimise = window.standardWindowButton(.miniaturizeButton),
      let zoom = window.standardWindowButton(.zoomButton),
      let titleBar = close.superview,
      let container = titleBar.superview,
      let frameView = container.superview
    else {
      return
    }

    // The container clips clicks, so it has to be as tall as the header for
    // buttons in the middle of it to work.
    let containerFrame = NSRect(
      x: container.frame.minX,
      y: frameView.isFlipped ? 0 : frameView.bounds.height - headerHeight,
      width: container.frame.width,
      height: headerHeight)
    if container.frame != containerFrame { container.frame = containerFrame }

    let spacing = minimise.frame.minX - close.frame.minX
    for (index, button) in [close, minimise, zoom].enumerated() {
      let origin = NSPoint(
        x: leadingInset + CGFloat(index) * spacing,
        y: (titleBar.bounds.height - button.frame.height) / 2)
      if button.frame.origin != origin { button.setFrameOrigin(origin) }
    }
  }
}

/// Tells Dart which languages the Mac itself is set to, over the
/// "brainrot/language" method channel.
///
/// Flutter only knows the languages of this app, and those can differ: System
/// Settings lets anybody give one app a language of its own. The names of
/// macOS's own things follow the Mac.
class LanguageChannel: NSObject {
  init(messenger: FlutterBinaryMessenger) {
    super.init()
    FlutterMethodChannel(name: "brainrot/language", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        switch call.method {
        case "languagesOfMac": result(Self.languagesOfMac())
        default: result(FlutterMethodNotImplemented)
        }
      }
  }

  private static func languagesOfMac() -> [String] {
    let key = "AppleLanguages"
    // To try the app on a Mac in another language: -AppleLanguages '(ja)'.
    let arguments = UserDefaults.standard.volatileDomain(
      forName: UserDefaults.argumentDomain)
    if let languages = arguments[key] as? [String] { return languages }
    let global = CFPreferencesCopyValue(
      key as CFString, kCFPreferencesAnyApplication,
      kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    return global as? [String] ?? Locale.preferredLanguages
  }
}

/// Bridges system sleep, wake, screen lock and idle information to Dart over
/// the "brainrot/system_activity" method channel.
class SystemActivityChannel: NSObject {
  private let channel: FlutterMethodChannel

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: "brainrot/system_activity", binaryMessenger: messenger)
    super.init()

    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "getActivityState":
        result([
          "idleSeconds": self?.secondsSinceLastInput() ?? 0.0,
          "displaySleepPrevented": self?.isDisplaySleepPrevented() ?? false,
          "screenLocked": self?.isScreenLocked() ?? false,
          "displayAsleep": CGDisplayIsAsleep(CGMainDisplayID()) != 0,
        ])
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    let workspace = NSWorkspace.shared.notificationCenter
    workspace.addObserver(
      self, selector: #selector(willSleep),
      name: NSWorkspace.willSleepNotification, object: nil)
    workspace.addObserver(
      self, selector: #selector(didWake),
      name: NSWorkspace.didWakeNotification, object: nil)
    workspace.addObserver(
      self, selector: #selector(screensDidSleep),
      name: NSWorkspace.screensDidSleepNotification, object: nil)
    workspace.addObserver(
      self, selector: #selector(screensDidWake),
      name: NSWorkspace.screensDidWakeNotification, object: nil)

    // Lock and unlock are only published on the distributed center.
    // Deliver immediately: AppKit otherwise holds distributed notifications
    // back while the app is not active, which is this app's normal state.
    // The lock state is also read directly on every poll, so a held-back or
    // missing notification can never leave recording stopped.
    let distributed = DistributedNotificationCenter.default()
    distributed.addObserver(
      self, selector: #selector(screenLocked),
      name: NSNotification.Name("com.apple.screenIsLocked"), object: nil,
      suspensionBehavior: .deliverImmediately)
    distributed.addObserver(
      self, selector: #selector(screenUnlocked),
      name: NSNotification.Name("com.apple.screenIsUnlocked"), object: nil,
      suspensionBehavior: .deliverImmediately)
  }

  deinit {
    NSWorkspace.shared.notificationCenter.removeObserver(self)
    DistributedNotificationCenter.default().removeObserver(self)
  }

  @objc private func willSleep() { sendEvent("willSleep") }
  @objc private func didWake() { sendEvent("didWake") }
  @objc private func screensDidSleep() { sendEvent("screensDidSleep") }
  @objc private func screensDidWake() { sendEvent("screensDidWake") }
  @objc private func screenLocked() { sendEvent("screenLocked") }
  @objc private func screenUnlocked() { sendEvent("screenUnlocked") }

  private func sendEvent(_ name: String) {
    channel.invokeMethod("systemEvent", arguments: name)
  }

  /// Whether the login session's screen is locked, read from the session
  /// dictionary so it is true even when the lock notification was never
  /// delivered.
  private func isScreenLocked() -> Bool {
    guard let session = CGSessionCopyCurrentDictionary() as? [String: Any]
    else {
      return false
    }
    return (session["CGSSessionScreenIsLocked"] as? NSNumber)?.boolValue
      ?? false
  }

  /// Seconds since the last keyboard, mouse or scroll input in this session.
  private func secondsSinceLastInput() -> Double {
    let types: [CGEventType] = [
      .keyDown, .mouseMoved, .leftMouseDown, .rightMouseDown,
      .otherMouseDown, .scrollWheel, .leftMouseDragged, .rightMouseDragged,
    ]
    return types.map {
      CGEventSource.secondsSinceLastEventType(
        .combinedSessionState, eventType: $0)
    }.min() ?? 0
  }

  /// Whether some process holds a power assertion that keeps the display
  /// awake, as video players and call apps do. Input-less time is then
  /// still real use. The literals are the values of the IOKit CFSTR macros
  /// kIOPMAssertionTypeNoDisplaySleep and
  /// kIOPMAssertionTypePreventUserIdleDisplaySleep, which Swift cannot see.
  private func isDisplaySleepPrevented() -> Bool {
    var assertionsRef: Unmanaged<CFDictionary>?
    guard IOPMCopyAssertionsStatus(&assertionsRef) == kIOReturnSuccess,
      let assertions = assertionsRef?.takeRetainedValue() as? [String: Int]
    else {
      return false
    }
    return (assertions["NoDisplaySleepAssertion"] ?? 0) > 0
      || (assertions["PreventUserIdleDisplaySleep"] ?? 0) > 0
  }
}
