import Cocoa

/// Everything the menu bar item and its panel show.
///
/// The values arrive ready-made from Dart (lib/services/menu_bar_service.dart)
/// over the channel; nothing on this side composes text or computes blocks.
/// This file has no Flutter imports, so macos/native_preview can compile it
/// alone and render the panel outside the app.
struct MenuBarState {
  /// The language of the texts, as "vi"; it decides the fonts.
  var language = "vi"
  var title = ""
  var itemLabel = "brainrot"
  var heading = ""
  var running = false
  var primary = ""
  var primaryAction = "start"
  var secondary = ""
  var secondaryAction = "open"
  var open = MenuWords.current.open
  var quit = MenuWords.current.quit
  var axisStart = ""
  var axisEnd = ""
  var stripLabel = ""
  var now: CGFloat?
  var blocks: [StripBlock] = []
  /// What the third button does, for its tooltip and for screen readers.
  var screenOff = ""
  /// The number of the countdown after which the screen goes off, while one
  /// runs. The item then shows its seconds, and a click on it cancels.
  var screenOffCountdown: Int?
  /// What went wrong and has to be said, above the heading; mostly empty.
  var notice = ""

  init() {}

  init(from args: [String: Any]) {
    language = args["language"] as? String ?? "vi"
    title = args["title"] as? String ?? ""
    itemLabel = args["itemLabel"] as? String ?? "brainrot"
    heading = args["heading"] as? String ?? ""
    running = args["running"] as? Bool ?? false
    primary = args["primary"] as? String ?? ""
    primaryAction = args["primaryAction"] as? String ?? "start"
    secondary = args["secondary"] as? String ?? ""
    secondaryAction = args["secondaryAction"] as? String ?? "open"
    open = args["open"] as? String ?? open
    quit = args["quit"] as? String ?? quit
    axisStart = args["axisStart"] as? String ?? ""
    axisEnd = args["axisEnd"] as? String ?? ""
    stripLabel = args["stripLabel"] as? String ?? ""
    screenOff = args["screenOff"] as? String ?? ""
    screenOffCountdown = args["screenOffCountdown"] as? Int
    notice = args["notice"] as? String ?? ""
    if let fraction = args["now"] as? Double { now = CGFloat(fraction) }
    if let list = args["blocks"] as? [[String: Any]] {
      blocks = list.compactMap { entry in
        guard let from = entry["from"] as? Double,
          let to = entry["to"] as? Double,
          let group = entry["group"] as? Int
        else { return nil }
        return StripBlock(from: CGFloat(from), to: CGFloat(to), group: group)
      }
    }
  }
}

/// The two entries of the menu, for the moment before Dart speaks: a hidden
/// app must be reachable whatever happens to Dart. Everything else waits.
///
/// Keep in step with menuBar.open and menuBar.quit in lib/i18n, and with how
/// lib/i18n/language.dart chooses; test/ui/native_texts_test.dart compares.
enum MenuWords {
  static let byLanguage: [String: (open: String, quit: String)] = [
    "vi": ("Mở brainrot", "Thoát"),
    "en": ("Open brainrot", "Quit"),
    "ja": ("brainrotを開く", "brainrotを終了"),
    "ru": ("Открыть brainrot", "Завершить brainrot"),
  ]

  static var current: (open: String, quit: String) {
    byLanguage[
      language(stored: UserDefaults.standard.string(forKey: languageKey))]!
  }

  static let languageKey = "flutter.ui_language"

  /// The language of the app when `stored` is under `languageKey`.
  static func language(stored: String?) -> String {
    // As shared_preferences stores it: JSON, so the word is in quotes.
    let stored = stored?
      .trimmingCharacters(in: CharacterSet(charactersIn: "\""))
    if stored == "mac" {
      return Locale.preferredLanguages.lazy.map { String($0.prefix(2)) }
        .first { byLanguage[$0] != nil } ?? "en"
    }
    return stored.flatMap { byLanguage[$0] == nil ? nil : $0 } ?? "vi"
  }
}

/// One coloured piece of the strip, as fractions of its width.
struct StripBlock {
  var from: CGFloat
  var to: CGFloat
  /// Index into work, distracting, other; see PanelColors.ofGroup.
  var group: Int
}

/// Keep in step with UiColors in lib/ui/ui_theme.dart.
enum PanelColors {
  static let ink = rgb(0x12_17_22)
  static let muted = rgb(0x57_60_71)
  static let line = rgb(0xDC_E1_E9)
  static let track = rgb(0xE9_ED_F2)
  static let surface = NSColor.white
  static let work = rgb(0x1F_5B_D8)
  static let distracting = rgb(0xE8_57_2F)
  static let other = rgb(0xA9_B2_BF)

  static func ofGroup(_ index: Int) -> NSColor {
    switch index {
    case 0: return work
    case 1: return distracting
    default: return other
    }
  }

  private static func rgb(_ value: Int) -> NSColor {
    NSColor(
      srgbRed: CGFloat((value >> 16) & 0xFF) / 255,
      green: CGFloat((value >> 8) & 0xFF) / 255,
      blue: CGFloat(value & 0xFF) / 255,
      alpha: 1)
  }
}

/// The fonts of the interface, chosen like UiText in lib/ui/ui_theme.dart: Be
/// Vietnam Pro, in Russian Onest, and in Japanese Hiragino Sans of macOS for
/// what Be Vietnam Pro lacks. Ours ship with the Flutter assets; when one
/// cannot be found or registered, the system font steps in and nothing else
/// changes.
enum PanelFonts {
  static let files = [
    "be_vietnam_pro/BeVietnamPro-Regular.ttf",
    "be_vietnam_pro/BeVietnamPro-Medium.ttf",
    "be_vietnam_pro/BeVietnamPro-SemiBold.ttf",
    "be_vietnam_pro/BeVietnamPro-Bold.ttf",
    "onest/Onest.ttf",
  ]
  private static var registered = false

  static func register() {
    guard !registered else { return }
    registered = true
    guard
      let folder = Bundle.main.privateFrameworksURL?
        .appendingPathComponent("App.framework/Resources/flutter_assets/assets/fonts")
    else { return }
    for file in files {
      CTFontManagerRegisterFontsForURL(
        folder.appendingPathComponent(file) as CFURL, .process, nil)
    }
  }

  static func font(size: CGFloat, weight: NSFont.Weight, language: String)
    -> NSFont
  {
    let system = NSFont.systemFont(ofSize: size, weight: weight)
    let (name, number, hiragino): (String, Int, String)
    switch weight {
    case .semibold, .bold:
      (name, number, hiragino) = ("BeVietnamPro-SemiBold", 600, "HiraginoSans-W6")
    case .medium:
      (name, number, hiragino) = ("BeVietnamPro-Medium", 500, "HiraginoSans-W5")
    default:
      (name, number, hiragino) = ("BeVietnamPro-Regular", 400, "HiraginoSans-W3")
    }
    if language == "ru" {
      // One file with every weight in it; 'wght' is the axis that picks one.
      let weightAxis = 0x7767_6874
      let onest = NSFontDescriptor(fontAttributes: [
        .family: "Onest",
        .variation: [weightAxis: number],
      ])
      return NSFont(descriptor: onest, size: size) ?? system
    }
    guard let ours = NSFont(name: name, size: size) else { return system }
    guard language == "ja" else { return ours }
    let descriptor = ours.fontDescriptor.addingAttributes([
      .cascadeList: [NSFontDescriptor(name: hiragino, size: size)]
    ])
    return NSFont(descriptor: descriptor, size: size) ?? ours
  }
}

/// The sign for turning the screen off: on its button in the panel, and in
/// the menu bar while the seconds run.
enum PanelIcons {
  static func screenOff(size: CGFloat) -> NSImage? {
    NSImage(systemSymbolName: "powersleep", accessibilityDescription: nil)?
      .withSymbolConfiguration(.init(pointSize: size, weight: .medium))
  }

  /// [image] in one colour, for a button that is drawn by hand.
  static func tinted(_ image: NSImage, _ color: NSColor) -> NSImage {
    NSImage(size: image.size, flipped: false) { rect in
      image.draw(in: rect)
      color.set()
      rect.fill(using: .sourceAtop)
      return true
    }
  }
}

/// The panel under the menu bar item: working time, today's strip, two
/// buttons with words and one with a sign, which turns the screen off.
/// apply(_:) swaps everything for a new state.
final class PanelViewController: NSViewController {
  /// The action of the third button; Dart counts the seconds.
  static let screenOffAction = "screenOff"

  /// 320 in docs/design/day-strip.html, which has two buttons. With the
  /// third one the row needs 345 in English ("Focus for 25 minutes", "Open
  /// app") and 321 in Russian; a row that does not fit would cut its words.
  static let width: CGFloat = 348
  private static let margin: CGFloat = 16

  var onAction: ((String) -> Void)?
  var onClose: (() -> Void)?

  private let notice = NSTextField(wrappingLabelWithString: "")
  private let heading = NSTextField(labelWithString: "")
  private let strip = StripView()
  private let axisLeft = NSTextField(labelWithString: "")
  private let axisRight = NSTextField(labelWithString: "")
  private let primary = PanelButton(style: .primary)
  private let secondary = PanelButton(style: .ghost)
  private let screenOff = PanelButton(style: .ghost)
  private let column = NSStackView()
  private var state = MenuBarState()

  override func loadView() {
    PanelFonts.register()
    let content = PanelKeyView()
    content.onCancel = { [weak self] in self?.onClose?() }
    content.translatesAutoresizingMaskIntoConstraints = false

    notice.textColor = PanelColors.ink
    notice.preferredMaxLayoutWidth =
      PanelViewController.width - 2 * PanelViewController.margin
    notice.isSelectable = false

    heading.textColor = PanelColors.ink
    heading.lineBreakMode = .byTruncatingTail
    heading.maximumNumberOfLines = 1
    // A long heading truncates; it must never widen the panel.
    heading.setContentCompressionResistancePriority(
      .defaultLow, for: .horizontal)

    for label in [axisLeft, axisRight] {
      label.textColor = PanelColors.muted
    }

    primary.onPress = { [weak self] in
      guard let self else { return }
      self.onAction?(self.state.primaryAction)
    }
    secondary.onPress = { [weak self] in
      guard let self else { return }
      self.onAction?(self.state.secondaryAction)
    }
    screenOff.icon = PanelIcons.screenOff(size: 15)
    screenOff.onPress = { [weak self] in
      self?.onAction?(PanelViewController.screenOffAction)
    }
    // Return starts the session or pauses it, Escape closes; see
    // PanelKeyView for Escape.
    primary.keyEquivalent = "\r"

    let axis = NSStackView(views: [axisLeft, NSView(), axisRight])
    axis.orientation = .horizontal
    axis.distribution = .fill

    let buttons = NSStackView(views: [primary, secondary])
    buttons.orientation = .horizontal
    buttons.spacing = 8
    // At the far end of the row: it is not about the session.
    buttons.addView(screenOff, in: .trailing)
    primary.setContentHuggingPriority(.defaultLow, for: .horizontal)
    secondary.setContentHuggingPriority(.defaultHigh, for: .horizontal)
    screenOff.setContentHuggingPriority(.required, for: .horizontal)

    for view in [notice, heading, strip, axis, buttons] {
      column.addArrangedSubview(view)
    }
    column.orientation = .vertical
    column.alignment = .leading
    column.spacing = 0
    column.setCustomSpacing(10, after: notice)
    column.setCustomSpacing(14, after: heading)
    column.setCustomSpacing(5, after: strip)
    column.setCustomSpacing(14, after: axis)
    column.translatesAutoresizingMaskIntoConstraints = false
    content.addSubview(column)

    NSLayoutConstraint.activate([
      content.widthAnchor.constraint(
        equalToConstant: PanelViewController.width),
      column.topAnchor.constraint(equalTo: content.topAnchor, constant: 16),
      column.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
      column.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),
      column.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -16),
      notice.widthAnchor.constraint(equalTo: column.widthAnchor),
      heading.widthAnchor.constraint(equalTo: column.widthAnchor),
      strip.widthAnchor.constraint(equalTo: column.widthAnchor),
      axis.widthAnchor.constraint(equalTo: column.widthAnchor),
      buttons.widthAnchor.constraint(equalTo: column.widthAnchor),
    ])

    view = content
    apply(state)
  }

  func apply(_ state: MenuBarState) {
    self.state = state
    guard isViewLoaded else { return }
    let language = state.language
    heading.font = PanelFonts.font(
      size: 19, weight: .semibold, language: language)
    for label in [axisLeft, axisRight] {
      label.font = PanelFonts.font(
        size: 11, weight: .regular, language: language)
    }
    for button in [primary, secondary] { button.language = language }
    notice.font = PanelFonts.font(
      size: 13, weight: .medium, language: language)
    notice.stringValue = state.notice
    // A hidden line takes no room in the column.
    notice.isHidden = state.notice.isEmpty
    heading.stringValue = state.heading
    strip.blocks = state.blocks
    strip.now = state.now
    strip.label = state.stripLabel
    axisLeft.stringValue = state.axisStart
    axisRight.stringValue = state.axisEnd
    primary.title = state.primary
    secondary.title = state.secondary
    // A sign has no words of its own: these are what it is called.
    screenOff.words = state.screenOff
    // Not view.fittingSize: that never gets smaller than the size it was given
    // before, and the lines of Onest are lower than those of Be Vietnam Pro.
    preferredContentSize = NSSize(
      width: PanelViewController.width,
      height: column.fittingSize.height + 2 * PanelViewController.margin)
  }
}

/// Catches Escape inside the panel.
final class PanelKeyView: NSView {
  var onCancel: (() -> Void)?

  override var acceptsFirstResponder: Bool { true }

  override func cancelOperation(_ sender: Any?) {
    onCancel?()
  }
}

/// Today's strip, drawn exactly like DayStrip with StripSize.small at height
/// 40 in lib/ui/day_strip.dart: track radius 4, block radius 3, gap 2, and a
/// two-pixel line for the current time with an overhang of 4.
final class StripView: NSView {
  var blocks: [StripBlock] = [] { didSet { needsDisplay = true } }
  var now: CGFloat? { didSet { needsDisplay = true } }
  var label = "" { didSet { setAccessibilityLabel(label) } }

  private let overhang: CGFloat = 4
  private let stripHeight: CGFloat = 40

  override init(frame: NSRect) {
    super.init(frame: frame)
    setAccessibilityElement(true)
    setAccessibilityRole(.image)
    translatesAutoresizingMaskIntoConstraints = false
    heightAnchor.constraint(equalToConstant: stripHeight + 2 * overhang)
      .isActive = true
  }

  required init?(coder: NSCoder) { fatalError("not used") }

  override var isFlipped: Bool { true }

  override func draw(_ dirtyRect: NSRect) {
    let width = bounds.width
    let track = NSRect(x: 0, y: overhang, width: width, height: stripHeight)
    PanelColors.track.setFill()
    NSBezierPath(roundedRect: track, xRadius: 4, yRadius: 4).fill()

    for block in blocks {
      let left = (block.from * width).rounded()
      let right = (block.to * width).rounded()
      let full = max(right - left, 1)
      // Narrow blocks give up less of their width, so that five minutes
      // never disappear; same rule as the strip in the window.
      let gap: CGFloat = full >= 6 ? 2 : full / 4
      let shown = max(full - gap, 1)
      let rect = NSRect(x: left, y: track.minY, width: shown, height: track.height)
      PanelColors.ofGroup(block.group).setFill()
      let radius = min(3, shown / 3)
      NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
    }

    if let now {
      let x = (now * width).rounded()
      PanelColors.ink.setFill()
      NSRect(x: x - 1, y: 0, width: 2, height: bounds.height).fill()
    }
  }
}

/// The buttons of the panel, drawn like UiButton in lib/ui/controls.dart:
/// primary is ink on white text, ghost is white with a hairline border.
final class PanelButton: NSButton {
  enum Style { case primary, ghost }

  var onPress: (() -> Void)?

  /// Of the title; set it first.
  var language = "vi"

  /// A sign in the place of a title. The button is then as wide as it is
  /// high, and needs a tooltip and a name for screen readers.
  var icon: NSImage? {
    didSet {
      title = ""
      image = icon.map {
        PanelIcons.tinted($0, style == .primary ? .white : PanelColors.ink)
      }
      imagePosition = icon == nil ? .noImage : .imageOnly
      invalidateIntrinsicContentSize()
    }
  }

  /// What a button with a sign is called: its tooltip, and what a screen
  /// reader says. Both are set only when the words change. The panel is told
  /// everything anew with every update, which is every second while a
  /// session counts down, and a tooltip that is set again may begin its wait
  /// anew each time and never show.
  var words = "" {
    didSet {
      guard words != oldValue else { return }
      toolTip = words
      setAccessibilityLabel(words)
    }
  }

  private let style: Style
  private var hovered = false

  init(style: Style) {
    self.style = style
    super.init(frame: .zero)
    isBordered = false
    setButtonType(.momentaryPushIn)
    target = self
    action = #selector(pressed)
    translatesAutoresizingMaskIntoConstraints = false
    heightAnchor.constraint(equalToConstant: 34).isActive = true
    addTrackingArea(
      NSTrackingArea(
        rect: .zero,
        options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
        owner: self))
  }

  required init?(coder: NSCoder) { fatalError("not used") }

  override var title: String {
    didSet {
      let paragraph = NSMutableParagraphStyle()
      paragraph.alignment = .center
      attributedTitle = NSAttributedString(
        string: title,
        attributes: [
          .font: PanelFonts.font(
            size: 13, weight: style == .primary ? .semibold : .medium,
            language: language),
          .foregroundColor: style == .primary
            ? NSColor.white : PanelColors.ink,
          .paragraphStyle: paragraph,
        ])
    }
  }

  // Drawn by hand instead of through layer properties, so that the shape is
  // the same on screen and in the offscreen renders of native_preview.
  override func draw(_ dirtyRect: NSRect) {
    let shape = NSBezierPath(
      roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 8, yRadius: 8)
    switch style {
    case .primary:
      (hovered ? PanelColors.ink.withAlphaComponent(0.85) : PanelColors.ink)
        .setFill()
      shape.fill()
    case .ghost:
      (hovered ? PanelColors.track : PanelColors.surface).setFill()
      shape.fill()
      PanelColors.line.setStroke()
      shape.lineWidth = 1
      shape.stroke()
    }
    super.draw(dirtyRect)
  }

  override func mouseEntered(with event: NSEvent) {
    hovered = true
    needsDisplay = true
  }

  override func mouseExited(with event: NSEvent) {
    hovered = false
    needsDisplay = true
  }

  override var intrinsicContentSize: NSSize {
    if icon != nil { return NSSize(width: 34, height: 34) }
    var size = super.intrinsicContentSize
    size.width += 28
    return size
  }

  @objc private func pressed() { onPress?() }
}
