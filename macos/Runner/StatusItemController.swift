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
final class StatusItemController: NSObject, NSPopoverDelegate {
  private let channel: FlutterMethodChannel
  private var statusItem: NSStatusItem?
  private var popover: NSPopover?
  private let panel = PanelViewController()
  private var state = MenuBarState()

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
      case "quitting":
        // The button of the panel: Dart has stored everything and ends the
        // process itself. Should that hang, the process still ends.
        QuitDeadline.start()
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
    // A template image: macOS recolours it for light and dark menu bars and
    // for the pressed state.
    let icon =
      NSImage(
        systemSymbolName: "brain.head.profile",
        accessibilityDescription: "brainrot")
      ?? NSImage(named: "AppIcon")
    icon?.isTemplate = true
    button.image = icon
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

  private func send(_ action: String) {
    channel.invokeMethod("action", arguments: action)
  }
}
