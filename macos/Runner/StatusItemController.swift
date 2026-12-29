import Cocoa
import FlutterMacOS

/// What the app delegate needs from the channel side: reopening from the
/// Finder, the Dock or Spotlight, and flushing before the app ends.
final class AppBridge {
  static let shared = AppBridge()

  /// Stores the open session in Dart, then calls back; applicationShouldTerminate waits for it, with its own time limit.
  var requestFlush: ((@escaping () -> Void) -> Void)?

  /// Tells Dart the window was brought back natively, so it can put the
  /// app back into the Dock and the app switcher.
  ///
  /// This has to stay. For a window that was closed to the menu bar,
  /// showMainWindow alone brings the app to the front only sometimes (4 of 18
  /// tries), because the app has just come back from being an accessory. It is
  /// Dart that then shows and focuses the window once more (15 of 15); see
  /// showFromBackground in lib/services/tray_service.dart.
  var notifyOpened: (() -> Void)?

  /// Brings the hidden main window back without any help from Dart.
  func showMainWindow() {
    NSApp.setActivationPolicy(.regular)
    for window in NSApp.windows where window is MainFlutterWindow {
      window.makeKeyAndOrderFront(nil)
    }
    NSApp.activate(ignoringOtherApps: true)
    notifyOpened?()
  }
}

/// The menu bar item: the brain as a template image that suits light and
/// dark menu bars, today's working time beside it, a panel with the day
/// strip, and a small right-click menu with open and quit.
///
/// Everything shown comes ready-made from Dart over the "brainrot/menu_bar"
/// channel (lib/services/menu_bar_service.dart); clicks go back the same way
/// as "action" calls, so all behaviour stays in Dart.
///
/// One thing is decided here: the third button of the panel turns the screen
/// off after five seconds that Dart counts, and whether it still may when
/// they are over is for ScreenOff to say. A click on the item in those
/// seconds cancels, and that click arrives here first.
final class StatusItemController: NSObject, NSPopoverDelegate {
  private let channel: FlutterMethodChannel
  private var statusItem: NSStatusItem?
  private var popover: NSPopover?
  private let panel = PanelViewController()
  private var state = MenuBarState()

  /// A template image: macOS recolours it for light and dark menu bars and
  /// for the pressed state.
  private let brain: NSImage? = {
    let icon =
      NSImage(
        systemSymbolName: "brain.head.profile",
        accessibilityDescription: "brainrot")
      ?? NSImage(named: "AppIcon")
    icon?.isTemplate = true
    return icon
  }()

  /// What the item wears while the seconds before the screen goes off run:
  /// the sign of the button that started them.
  private let screenOffSign: NSImage? = {
    let icon = PanelIcons.screenOff(size: 13)
    icon?.isTemplate = true
    return icon
  }()

  /// Whether Dart has spoken yet. Before that, the item works on its own:
  /// a hidden app must always be reachable, whatever happens to Dart.
  private var hasData = false

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: "brainrot/menu_bar", binaryMessenger: messenger)
    super.init()

    panel.onAction = { [weak self] action in
      self?.closePanel()
      self?.send(action)
    }
    panel.onClose = { [weak self] in self?.closePanel() }

    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "update":
        if let args = call.arguments as? [String: Any] {
          self?.hasData = true
          self?.apply(MenuBarState(from: args))
        }
        result(nil)
      case "turnScreenOff":
        // The five seconds of Dart are over, and the number says which
        // five. ScreenOff has the last word: a click that cancelled them, or
        // the end of the app, may still be on its way to Dart.
        ScreenOff.turnOff(countdown: call.arguments as? Int ?? -1) { outcome in
          result(outcome.message)
        }
      case "showPanel":
        // Dart has something to say that cannot wait for a click, and the
        // panel is where it stands.
        self?.showPanel()
        self?.announceNotice()
        result(nil)
      case "quitting":
        // The button of the panel: Dart has stored everything and ends the
        // process itself. Should that hang, the process still ends. A screen
        // that was about to go off stays on.
        ScreenOff.stayOnForQuitting()
        QuitDeadline.start()
        OneInstanceAtStart.stopAnswering()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    // The item exists from the first moment, with open and quit working
    // natively; Dart fills in the time and the panel when it is ready.
    install()

    AppBridge.shared.requestFlush = { [weak self] completion in
      guard let self else { return completion() }
      self.channel.invokeMethod("flush", arguments: nil) { _ in completion() }
    }
    AppBridge.shared.notifyOpened = { [weak self] in self?.send("open") }
  }

  private func apply(_ new: MenuBarState) {
    state = new
    if statusItem == nil { install() }
    guard let button = statusItem?.button else { return }
    button.image = state.screenOffCountdown == nil ? brain : screenOffSign
    button.attributedTitle = NSAttributedString(
      string: state.title.isEmpty ? "" : " " + state.title,
      attributes: [
        .font: NSFont.monospacedDigitSystemFont(
          ofSize: 12, weight: .semibold),
        .foregroundColor: NSColor.labelColor,
        // Sits on the baseline of the menu bar like the clock.
        .baselineOffset: 0.5,
      ])
    button.setAccessibilityLabel(state.itemLabel)
    panel.apply(state)
  }

  private func install() {
    let item = NSStatusBar.system.statusItem(
      withLength: NSStatusItem.variableLength)
    statusItem = item
    guard let button = item.button else { return }
    button.image = brain
    button.imagePosition = .imageLeading
    button.target = self
    button.action = #selector(clicked)
    button.sendAction(on: [.leftMouseUp, .rightMouseUp])
  }

  @objc private func clicked() {
    if NSApp.currentEvent?.type == .rightMouseUp || !hasData {
      // Without data there is no panel worth opening; the menu still
      // reaches open and quit.
      showMenu()
    } else if let countdown = state.screenOffCountdown {
      // The screen is about to go off, and this click stops that. It is
      // noted here before Dart hears of it: should Dart's clock run out on
      // the way, ScreenOff still knows.
      ScreenOff.cancel(countdown)
      send("cancelScreenOff")
    } else {
      togglePanel()
    }
  }

  private func showMenu() {
    guard let button = statusItem?.button else { return }
    let menu = NSMenu()
    let open = NSMenuItem(
      title: state.open, action: #selector(openApp), keyEquivalent: "")
    open.target = self
    menu.addItem(open)
    menu.addItem(.separator())
    let quit = NSMenuItem(
      title: state.quit, action: #selector(quitApp), keyEquivalent: "")
    quit.target = self
    menu.addItem(quit)
    menu.popUp(
      positioning: nil,
      at: NSPoint(x: 0, y: button.bounds.height + 4),
      in: button)
  }

  @objc private func openApp() {
    // Natively first: the window must come back even when Dart is stuck.
    // The bridge also tells Dart, which fixes the Dock state.
    AppBridge.shared.showMainWindow()
  }

  @objc private func quitApp() {
    // Through the normal macOS path, so applicationShouldTerminate stores
    // the open session first; same as Cmd+Q and logout.
    NSApp.terminate(nil)
  }

  private func togglePanel() {
    if popover?.isShown == true {
      closePanel()
      return
    }
    showPanel()
  }

  private func showPanel() {
    guard popover?.isShown != true else { return }
    // Dart answers with a fresh update before the user has finished looking.
    channel.invokeMethod("panelWillOpen", arguments: nil)

    let pop =
      popover
      ?? {
        let pop = NSPopover()
        // Transient: a click anywhere else closes it.
        pop.behavior = .transient
        // The design is light; a dark arrow around a white card would
        // clash, so the whole popover stays light like the window.
        pop.appearance = NSAppearance(named: .aqua)
        pop.contentViewController = panel
        pop.delegate = self
        popover = pop
        return pop
      }()
    panel.apply(state)
    guard let button = statusItem?.button else { return }
    pop.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    // So that Escape lands in the panel right away.
    pop.contentViewController?.view.window?
      .makeFirstResponder(pop.contentViewController?.view)
  }

  private func closePanel() { popover?.performClose(nil) }

  /// For whoever cannot see the panel open: a screen reader says the line
  /// that is new in it.
  private func announceNotice() {
    guard !state.notice.isEmpty else { return }
    NSAccessibility.post(
      element: NSApp as Any,
      notification: .announcementRequested,
      userInfo: [
        .announcement: state.notice,
        .priority: NSAccessibilityPriorityLevel.high.rawValue,
      ])
  }

  private func send(_ action: String) {
    channel.invokeMethod("action", arguments: action)
  }
}
