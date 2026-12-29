import AppKit

/// Runs OneInstance when the app starts, and asks its user when another
/// version is open.
enum OneInstanceAtStart {
  /// Kept, because the lock is held as long as this is there.
  private static var instance: OneInstance?

  /// Has to be called before anything reads or writes the data, also before
  /// DataMoveAtStart: then only the one that stays moves the old data, and
  /// nobody waits for that without a window. Comes back when this copy may
  /// go on, and otherwise ends it.
  static func run() {
    // Debug and Profile take no part. They have an id and data of their own,
    // and must run beside the installed app.
    if DataMoveAtStart.isSandboxed { return }
    guard let move = DataMoveAtStart.move else { return }

    let info = Bundle.main.infoDictionary ?? [:]
    let me = OneInstance.Copy(
      pid: getpid(),
      version: info["CFBundleShortVersionString"] as? String ?? "",
      build: info["CFBundleVersion"] as? String ?? "",
      path: place, started: (Date().timeIntervalSince1970 * 1000).rounded(.down))
    // A new account may not have it yet.
    try? FileManager.default.createDirectory(
      atPath: move.support, withIntermediateDirectories: true)
    let one = OneInstance(
      id: move.newID, file: "\(move.support)/\(move.newID).lock", me: me)
    one.ask = { ask($0, me, move) }
    one.quit = { NSRunningApplication(processIdentifier: $0)?.terminate() }
    one.focusSessions = { stored("flutter.focus_sessions") }
    one.show = show
    one.makeWay = { pid in
      // Since macOS 14 an app comes to the front only when the one there
      // lets it.
      if #available(macOS 14.0, *),
        let other = NSRunningApplication(processIdentifier: pid)
      {
        NSApp.yieldActivation(to: other)
      }
    }
    one.isInFront = {
      NSRunningApplication(processIdentifier: $0)?.isActive ?? false
    }
    one.isThisApp = {
      NSRunningApplication(processIdentifier: $0)?.bundleIdentifier == move.newID
    }
    instance = one
    if one.run() == .quit { exit(0) }
    // What the other one stored while it quit.
    CFPreferencesAppSynchronize(kCFPreferencesCurrentApplication)
  }

  /// See OneInstance.stopAnswering.
  static func stopAnswering() { instance?.stopAnswering() }

  /// The window may be hidden, or not be there yet: then a dialog is.
  private static func show() {
    if let dialog = NSApp.modalWindow {
      NSApp.activate(ignoringOtherApps: true)
      dialog.orderFrontRegardless()
      return
    }
    NSApp.unhide(nil)
    AppBridge.shared.showMainWindow()
    for window in NSApp.windows where window is MainFlutterWindow {
      if window.isMiniaturized { window.deminiaturize(nil) }
      // Above the others also when macOS does not let the app to the front.
      window.orderFrontRegardless()
    }
  }

  private static func ask(
    _ question: OneInstance.Question, _ me: OneInstance.Copy, _ move: DataMove
  ) -> Bool {
    let key = MenuWords.languageKey
    let language = MenuWords.language(
      stored: stored(key) ?? move.oldValue(of: key, unknown: "mac"))
    let words = OneInstanceWords.byLanguage[language]!
    switch question {
    case .otherVersion(let other):
      let (yes, no) = (words.fill(words.change, me, other), words.fill(words.keep, me, other))
      let text = words.fill(words.otherMeaning, me, other)
      // Return is for the newer one.
      if me.isNewer(than: other) {
        return DataMoveAtStart.ask(words.other, text, "", [yes, no])
      }
      return !DataMoveAtStart.ask(words.other, text, "", [no, yes], escape: 0)
    case .focusSession(let other):
      return DataMoveAtStart.ask(
        words.session, words.fill(words.sessionMeaning, me, other), "",
        [words.fill(words.keep, me, other)])
    case .noAnswer:
      return DataMoveAtStart.ask(
        words.noAnswer, words.noAnswerMeaning, "", [words.tryAgain, words.quit])
    }
  }

  /// As it is now, and not as it was when this copy was opened.
  private static func stored(_ key: String) -> String? {
    CFPreferencesAppSynchronize(kCFPreferencesCurrentApplication)
    return CFPreferencesCopyAppValue(
      key as CFString, kCFPreferencesCurrentApplication) as? String
  }

  /// Where this copy lies. An app that is opened where it was downloaded to
  /// runs from a made-up folder; macOS knows the real one, but says it only
  /// through a function without a header.
  private static var place: String {
    let url = Bundle.main.bundleURL
    typealias Original = @convention(c) (
      CFURL, UnsafeMutablePointer<Unmanaged<CFError>?>?
    ) -> Unmanaged<CFURL>?
    guard url.path.contains("/AppTranslocation/"),
      let security = dlopen(
        "/System/Library/Frameworks/Security.framework/Security", RTLD_LAZY),
      let symbol = dlsym(security, "SecTranslocateCreateOriginalPathForURL"),
      let original = unsafeBitCast(symbol, to: Original.self)(url as CFURL, nil)
    else { return url.path }
    return (original.takeRetainedValue() as URL).path
  }
}

/// What OneInstanceAtStart says, before Dart runs; see DataMoveWords.
/// `{this}` and `{open}` are versions, the other two are places.
struct OneInstanceWords {
  let other: String
  let otherMeaning: String
  let change: String
  let keep: String
  let session: String
  let sessionMeaning: String
  let noAnswer: String
  let noAnswerMeaning: String
  let tryAgain: String
  let quit: String

  func fill(
    _ text: String, _ this: OneInstance.Copy, _ open: OneInstance.Copy
  ) -> String {
    // The build only when it is the difference.
    func name(_ copy: OneInstance.Copy) -> String {
      this.version == open.version
        ? "\(copy.version) (\(copy.build))" : copy.version
    }
    func place(_ copy: OneInstance.Copy) -> String {
      (copy.path as NSString).abbreviatingWithTildeInPath
    }
    return
      text
      .replacingOccurrences(of: "{this}", with: name(this))
      .replacingOccurrences(of: "{open}", with: name(open))
      .replacingOccurrences(of: "{thisPlace}", with: place(this))
      .replacingOccurrences(of: "{openPlace}", with: place(open))
  }

  static let byLanguage: [String: OneInstanceWords] = [
    "vi": OneInstanceWords(
      other: "Một bản brainrot khác đang mở",
      otherMeaning:
        "Đang mở là bản {open}, ở:\n{openPlace}\n\nBạn vừa mở bản {this}, ở:\n{thisPlace}\n\nChỉ một bản chạy được, vì cả hai ghi vào cùng một chỗ. Nếu bạn chuyển, bản đang mở sẽ lưu dữ liệu rồi thoát.\n\nMuốn dùng hẳn bản vừa mở, hãy để nó trong Ứng dụng (Applications) thay cho bản kia.",
      change: "Chuyển sang {this}",
      keep: "Giữ bản {open}",
      session: "Một phiên tập trung đang chạy ở bản brainrot khác",
      sessionMeaning:
        "Đang mở là bản {open}, ở:\n{openPlace}\n\nBạn vừa mở bản {this}. Nếu chuyển bây giờ, phiên tập trung sẽ bị ngắt.\n\nKhi phiên kết thúc, hãy mở lại bản {this}.",
      noAnswer: "Bản brainrot đang mở chưa trả lời",
      noAnswerMeaning:
        "Bản này chưa thể chạy khi bản kia còn mở. Có thể bản kia đang bận.\n\nHãy chờ một chút rồi thử lại, hoặc thoát bản kia từ thanh menu. Nếu vẫn không được, hãy khởi động lại máy.",
      tryAgain: "Thử lại",
      quit: "Thoát"),
    "en": OneInstanceWords(
      other: "Another version of brainrot is already open",
      otherMeaning:
        "The open one is version {open}, in:\n{openPlace}\n\nYou just opened version {this}, in:\n{thisPlace}\n\nOnly one can run, because both write to the same records. If you switch, the open one stores its data and quits.\n\nTo keep using the one you just opened, put it in Applications in place of the other.",
      change: "Switch to {this}",
      keep: "Keep {open}",
      session: "A focus session is running in another version of brainrot",
      sessionMeaning:
        "The open one is version {open}, in:\n{openPlace}\n\nYou just opened version {this}. Switching now would break off the focus session.\n\nWhen the session is over, open version {this} again.",
      noAnswer: "The open brainrot doesn't answer",
      noAnswerMeaning:
        "This one can't run while the other is still open. The other may be busy.\n\nWait a moment and try again, or quit the other from the menu bar. If that doesn't help, restart your Mac.",
      tryAgain: "Try again",
      quit: "Quit"),
    "ja": OneInstanceWords(
      other: "別のバージョンのbrainrotが開いています",
      otherMeaning:
        "開いているのはバージョン{open}です：\n{openPlace}\n\n今開いたのはバージョン{this}です：\n{thisPlace}\n\nどちらも同じ場所に記録するため、同時には使えません。切り替えると、開いている方はデータを保存して終了します。\n\n今開いた方を使い続けるには、もう一方の代わりに「アプリケーション」フォルダに入れてください。",
      change: "{this}に切り替え",
      keep: "{open}のまま使用",
      session: "別のバージョンのbrainrotで集中セッションが進行中です",
      sessionMeaning:
        "開いているのはバージョン{open}です：\n{openPlace}\n\n今開いたのはバージョン{this}です。今切り替えると、集中セッションが途中で終わります。\n\nセッションが終わってから、バージョン{this}をもう一度開いてください。",
      noAnswer: "開いているbrainrotが応答しません",
      noAnswerMeaning:
        "もう一方が開いている間、このアプリは使えません。もう一方が処理中の可能性があります。\n\n少し待ってから再試行するか、メニューバーからもう一方を終了してください。それでもできない場合は、Macを再起動してください。",
      tryAgain: "再試行",
      quit: "終了"),
    "ru": OneInstanceWords(
      other: "Уже открыта другая версия brainrot",
      otherMeaning:
        "Открыта версия {open}, она здесь:\n{openPlace}\n\nВы только что открыли версию {this}, она здесь:\n{thisPlace}\n\nРаботать может только одна: обе пишут в одни и те же данные. Если перейти, открытая версия сохранит данные и завершит работу.\n\nЧтобы и дальше пользоваться той, что вы только что открыли, положите её в «Программы» вместо другой.",
      change: "Перейти на {this}",
      keep: "Оставить {open}",
      session: "В другой версии brainrot идёт сеанс фокуса",
      sessionMeaning:
        "Открыта версия {open}, она здесь:\n{openPlace}\n\nВы только что открыли версию {this}. Если перейти сейчас, сеанс фокуса прервётся.\n\nКогда сеанс закончится, откройте версию {this} снова.",
      noAnswer: "Открытый brainrot не отвечает",
      noAnswerMeaning:
        "Это приложение не может работать, пока открыто другое. Возможно, другое сейчас занято.\n\nПодождите немного и повторите попытку или завершите другое из строки меню. Если не поможет, перезагрузите Mac.",
      tryAgain: "Повторить",
      quit: "Завершить"),
  ]
}
