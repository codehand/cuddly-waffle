import Cocoa

/// Renders the menu bar panel and the menu bar item outside the app, so the
/// native drawing can be looked at and reviewed without ever launching
/// brainrot (which would write into the user's recorded data).
///
///   ./render.sh            writes PNGs into rendered/
///   ./render.sh --run      shows a live status item with sample data; it is
///                          a bare binary without a bundle identifier, so it
///                          cannot touch com.example.brainrot preferences.
///                          Its buttons only print their action: the one
///                          that turns the screen off leaves it on
///   ./render.sh --states <file> <folder>
///                          the panel in every language, from a file that
///                          test/tools/panel_states_test.dart writes
///
/// Compiled together with ../Runner/MenuBarPanelView.swift: what is rendered
/// here is the same code the app runs.

// The sample day of docs/design/day-strip.html: minutes of the day over a
// 07:00 to 20:00 range, and the group of each block.
let rangeStart = 420, rangeEnd = 1200
let sampleBlocks: [(from: Int, to: Int, group: Int)] = [
  (480, 497, 2), (497, 560, 0), (560, 578, 1), (578, 640, 0), (640, 652, 1),
  (652, 700, 0), (700, 722, 1), (790, 806, 2), (806, 896, 0), (896, 908, 1),
  (908, 920, 0),
]

func fraction(_ minute: Int) -> CGFloat {
  CGFloat(minute - rangeStart) / CGFloat(rangeEnd - rangeStart)
}

func sampleState() -> MenuBarState {
  var state = MenuBarState()
  state.title = "4h35"
  state.itemLabel = "brainrot, làm việc 4 giờ 35 phút"
  state.heading = "Làm việc 4 giờ 35 phút"
  state.primary = "Tập trung 25 phút"
  state.primaryAction = "start"
  state.secondary = "Mở app"
  state.secondaryAction = "open"
  state.open = "Mở brainrot"
  state.quit = "Thoát"
  state.axisStart = "07:00"
  state.axisEnd = "20:00"
  state.stripLabel = "Dải hôm nay: làm việc 4 giờ 35 phút, dùng máy 6 giờ"
  state.screenOff = "Tắt màn hình"
  state.now = fraction(920)
  state.blocks = sampleBlocks.map {
    StripBlock(from: fraction($0.from), to: fraction($0.to), group: $0.group)
  }
  return state
}

func runningState() -> MenuBarState {
  var state = sampleState()
  state.title = "14:32"
  state.itemLabel = "Pomodoro, còn lại 14:32"
  state.heading = "Còn lại 14:32"
  state.running = true
  state.primary = "Tạm dừng"
  state.primaryAction = "pause"
  state.secondary = "Kết thúc"
  state.secondaryAction = "end"
  return state
}

func emptyState() -> MenuBarState {
  var state = sampleState()
  state.title = ""
  state.itemLabel = "brainrot"
  state.heading = "Chưa có thời gian làm việc"
  state.stripLabel = "Dải hôm nay, chưa có dữ liệu"
  state.blocks = []
  state.now = fraction(920)
  return state
}

/// macOS did not turn the screen off: the panel opens by itself and says so.
func failedState() -> MenuBarState {
  var state = sampleState()
  state.notice = "Không tắt được màn hình. macOS không thực hiện lệnh này."
  return state
}

/// The fonts the app registers from its own bundle; here they come straight
/// from the repository.
func registerFonts() {
  let fonts = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()  // native_preview
    .deletingLastPathComponent()  // macos
    .deletingLastPathComponent()  // repository
    .appendingPathComponent("assets/fonts")
  for file in PanelFonts.files {
    CTFontManagerRegisterFontsForURL(
      fonts.appendingPathComponent(file) as CFURL, .process, nil)
  }
}

/// Panels with what Dart sends, in every language: the file is written by
/// test/tools/panel_states_test.dart.
func renderStates(from file: String, to folder: URL) {
  let states =
    try! JSONSerialization.jsonObject(
      with: Data(contentsOf: URL(fileURLWithPath: file))) as! [String: [String: Any]]
  for (name, state) in states {
    write(
      panelView(MenuBarState(from: state)),
      to: folder.appendingPathComponent("\(name).png"))
  }
}

func write(_ view: NSView, scale: CGFloat = 2, to url: URL) {
  view.layoutSubtreeIfNeeded()
  if view.frame.size == .zero { view.setFrameSize(view.fittingSize) }
  let size = view.frame.size
  guard
    let rep = NSBitmapImageRep(
      bitmapDataPlanes: nil,
      pixelsWide: Int(size.width * scale),
      pixelsHigh: Int(size.height * scale),
      bitsPerSample: 8,
      samplesPerPixel: 4,
      hasAlpha: true,
      isPlanar: false,
      colorSpaceName: .calibratedRGB,
      bytesPerRow: 0,
      bitsPerPixel: 0)
  else { fatalError("no bitmap") }
  rep.size = size
  NSGraphicsContext.saveGraphicsState()
  let context = NSGraphicsContext(bitmapImageRep: rep)!
  NSGraphicsContext.current = context
  (view.effectiveAppearance).performAsCurrentDrawingAppearance {
    view.displayIgnoringOpacity(view.bounds, in: context)
  }
  NSGraphicsContext.restoreGraphicsState()
  try! rep.representation(using: .png, properties: [:])!.write(to: url)
  print("wrote \(url.path)")
}

/// Controllers of rendered panels, kept alive until the renders are written.
var liveControllers: [PanelViewController] = []

/// The panel exactly as the popover shows it, on a white card.
func panelView(_ state: MenuBarState) -> NSView {
  let controller = PanelViewController()
  liveControllers.append(controller)
  _ = controller.view
  controller.apply(state)
  let card = NSView()
  card.translatesAutoresizingMaskIntoConstraints = false
  card.wantsLayer = true
  card.layer?.backgroundColor = NSColor.white.cgColor
  card.layer?.cornerRadius = 12
  let inner = controller.view
  card.addSubview(inner)
  NSLayoutConstraint.activate([
    inner.topAnchor.constraint(equalTo: card.topAnchor),
    inner.bottomAnchor.constraint(equalTo: card.bottomAnchor),
    inner.leadingAnchor.constraint(equalTo: card.leadingAnchor),
    inner.trailingAnchor.constraint(equalTo: card.trailingAnchor),
  ])
  return card
}

/// What the status item roughly looks like in a light or dark menu bar: the
/// brain as a template image and the time beside it. With [secondsLeft],
/// as in the seconds before the screen goes off: the sign of that button and
/// the seconds.
func menuBarMock(dark: Bool, secondsLeft: Int? = nil) -> NSView {
  let bar = NSView(frame: NSRect(x: 0, y: 0, width: 220, height: 32))
  bar.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
  bar.wantsLayer = true
  bar.layer?.backgroundColor =
    (dark
      ? NSColor(srgbRed: 0.12, green: 0.13, blue: 0.16, alpha: 1)
      : NSColor(srgbRed: 0.94, green: 0.95, blue: 0.96, alpha: 1)).cgColor

  let icon = NSImageView()
  icon.image =
    secondsLeft == nil
    ? NSImage(
      systemSymbolName: "brain.head.profile", accessibilityDescription: nil)
    : PanelIcons.screenOff(size: 13)
  icon.image?.isTemplate = true
  icon.contentTintColor = dark ? .white : .black
  icon.translatesAutoresizingMaskIntoConstraints = false

  let title = NSTextField(
    labelWithString: secondsLeft.map { "\($0)" } ?? "4h35")
  title.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
  title.textColor = dark ? .white : .black
  title.translatesAutoresizingMaskIntoConstraints = false

  let clock = NSTextField(labelWithString: "T4 23/12 15:20")
  clock.font = NSFont.systemFont(ofSize: 12, weight: .medium)
  clock.textColor = dark ? .white : .black
  clock.translatesAutoresizingMaskIntoConstraints = false

  bar.addSubview(icon)
  bar.addSubview(title)
  bar.addSubview(clock)
  NSLayoutConstraint.activate([
    icon.leadingAnchor.constraint(equalTo: bar.leadingAnchor, constant: 14),
    icon.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
    icon.widthAnchor.constraint(equalToConstant: 18),
    title.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 4),
    title.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
    clock.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -14),
    clock.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
  ])
  return bar
}

/// A live status item to click around in; nothing of brainrot runs here.
func runInteractive() {
  let app = NSApplication.shared
  app.setActivationPolicy(.accessory)

  let item = NSStatusBar.system.statusItem(
    withLength: NSStatusItem.variableLength)
  let icon = NSImage(
    systemSymbolName: "brain.head.profile", accessibilityDescription: nil)
  icon?.isTemplate = true
  item.button?.image = icon
  item.button?.imagePosition = .imageLeading
  item.button?.title = " 4h35"

  let panel = PanelViewController()
  var state = sampleState()
  panel.apply(state)
  let popover = NSPopover()
  popover.behavior = .transient
  popover.appearance = NSAppearance(named: .aqua)
  popover.contentViewController = panel
  panel.onAction = { action in
    print("action: \(action)")
    state = action == "start" ? runningState() : sampleState()
    panel.apply(state)
  }
  panel.onClose = { popover.performClose(nil) }

  final class Clicker: NSObject {
    let popover: NSPopover
    init(_ popover: NSPopover) { self.popover = popover }
    @objc func click(_ sender: NSStatusBarButton) {
      popover.isShown
        ? popover.performClose(nil)
        : popover.show(
          relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
    }
  }
  let clicker = Clicker(popover)
  item.button?.target = clicker
  item.button?.action = #selector(Clicker.click(_:))

  print("The brain icon is now in the menu bar. Ctrl+C here to quit.")
  app.run()
}

// ---

registerFonts()
let arguments = CommandLine.arguments
if arguments.contains("--run") {
  runInteractive()
} else if let at = arguments.firstIndex(of: "--states") {
  _ = NSApplication.shared
  renderStates(
    from: arguments[at + 1], to: URL(fileURLWithPath: arguments[at + 2]))
} else {
  _ = NSApplication.shared
  let out = URL(
    fileURLWithPath: arguments.count > 1 ? arguments[1] : "rendered",
    isDirectory: true)
  try? FileManager.default.createDirectory(
    at: out, withIntermediateDirectories: true)
  write(panelView(sampleState()), to: out.appendingPathComponent("panel.png"))
  write(
    panelView(runningState()),
    to: out.appendingPathComponent("panel_running.png"))
  write(
    panelView(emptyState()), to: out.appendingPathComponent("panel_empty.png"))
  write(
    panelView(failedState()),
    to: out.appendingPathComponent("panel_screen_off_failed.png"))
  write(
    menuBarMock(dark: false, secondsLeft: 5),
    to: out.appendingPathComponent("menu_bar_item_screen_off_light.png"))
  write(
    menuBarMock(dark: true, secondsLeft: 5),
    to: out.appendingPathComponent("menu_bar_item_screen_off_dark.png"))
  write(
    menuBarMock(dark: false),
    to: out.appendingPathComponent("menu_bar_item_light.png"))
  write(
    menuBarMock(dark: true),
    to: out.appendingPathComponent("menu_bar_item_dark.png"))
}
