import AppKit
import Security

/// Runs DataMove when the app starts, and tells its user what came of it.
/// Whoever has never had the old version sees nothing.
enum DataMoveAtStart {
  /// The bundle id up to version 1.0.0.
  static let oldID = "com.example.brainrot"

  /// Has to be called before Flutter starts. Comes back when the app may go
  /// on, and otherwise ends it: an app that opened without the data would
  /// look as if everything were gone.
  static func run() {
    // Debug and Profile are sandboxed. They have a container of their own for
    // each id, cannot reach the data of an installed app, and only hold what
    // was made while working on the code. They start empty.
    if isSandboxed { return }
    guard let move else { return }
    // When the choice cannot be read, the language of the Mac.
    let words = DataMoveWords.byLanguage[
      MenuWords.language(
        stored: move.oldValue(of: MenuWords.languageKey, unknown: "mac"))]!
    let places = [move.oldFolder, move.oldPreferences]
      .filter { FileManager.default.fileExists(atPath: $0) }
      .joined(separator: "\n")

    while true {
      switch move.run() {
      case .nothingToDo:
        return
      case .moved:
        _ = ask(words.moved, words.movedMeaning, places, [words.goOn])
        return
      case .ownRecords:
        _ = ask(words.both, words.bothMeaning, places, [words.goOn])
        move.keepOwnRecords()
        return
      case .oldAppStays:
        _ = ask(words.stays, words.staysMeaning, "", [words.quit])
        exit(0)
      case .failed(let failure):
        let again = ask(
          words.failed, words.reason(failure) + "\n\n" + words.failedMeaning,
          places, [words.tryAgain, words.quit])
        if !again { exit(0) }
      }
    }
  }

  /// Nil when this is no app with the new id.
  static var move: DataMove? {
    guard let newID = Bundle.main.bundleIdentifier, newID != oldID,
      let library = FileManager.default.urls(
        for: .libraryDirectory, in: .userDomainMask
      ).first?.path
    else { return nil }
    return DataMove(
      oldID: oldID, newID: newID,
      support: "\(library)/Application Support",
      preferences: "\(library)/Preferences",
      quitOldApp: quitOldApp)
  }

  /// Whether the first button was clicked. Escape is the last one, or
  /// `escape`. OneInstanceAtStart asks in the same way.
  static func ask(
    _ title: String, _ text: String, _ places: String, _ buttons: [String],
    escape: Int? = nil
  ) -> Bool {
    let alert = NSAlert()
    alert.messageText = title
    alert.informativeText = text.replacingOccurrences(of: "{places}", with: places)
    for button in buttons { alert.addButton(withTitle: button) }
    let escape = escape ?? buttons.count - 1
    var monitor: Any?
    if escape > 0 {
      alert.buttons[escape].keyEquivalent = "\u{1b}"
    } else {
      // The first one has Return already, and a button has only one key.
      monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
        guard event.charactersIgnoringModifiers == "\u{1b}" else { return event }
        alert.buttons[0].performClick(nil)
        return nil
      }
    }
    defer { if let monitor { NSEvent.removeMonitor(monitor) } }
    // macOS may refuse to bring an app to the front, and the window of the old
    // one may be just where this one is.
    alert.window.level = .floating
    NSApp.activate(ignoringOtherApps: true)
    return alert.runModal() == .alertFirstButtonReturn
  }

  /// Asks as the Dock does, and waits. The old app needs up to five seconds:
  /// two for storing and three of its QuitDeadline. It is never killed.
  private static func quitOldApp() -> Bool {
    let running = NSRunningApplication.runningApplications(
      withBundleIdentifier: oldID
    ).map { app -> pid_t in
      app.terminate()
      return app.processIdentifier
    }
    let start = Date()
    // Not NSRunningApplication.isTerminated, which only changes while the
    // main thread takes events.
    while running.contains(where: { kill($0, 0) == 0 }) {
      if -start.timeIntervalSinceNow > 15 { return false }
      usleep(100_000)
    }
    return true
  }

  static var isSandboxed: Bool {
    guard let task = SecTaskCreateFromSelf(nil) else { return false }
    let value = SecTaskCopyValueForEntitlement(
      task, "com.apple.security.app-sandbox" as CFString, nil)
    return value as? Bool ?? false
  }
}

/// What DataMoveAtStart says. It speaks before Dart does, so its words are
/// here and not in lib/i18n. test/data_move_test.dart checks that no language
/// lacks one. `{places}` are the old folder and the old file.
struct DataMoveWords {
  let moved: String
  let movedMeaning: String
  let both: String
  let bothMeaning: String
  let stays: String
  let staysMeaning: String
  let failed: String
  let failedMeaning: String
  let diskFull: String
  let cannotRead: String
  let notStored: String
  let busy: String
  let other: String
  let goOn: String
  let tryAgain: String
  let quit: String

  func reason(_ failure: DataMove.Failure) -> String {
    switch failure {
    case .diskFull: return diskFull
    case .cannotRead(let path):
      return cannotRead.replacingOccurrences(of: "{path}", with: path)
    case .notStored: return notStored
    case .busy: return busy
    case .other(let detail):
      return other.replacingOccurrences(of: "{detail}", with: detail)
    }
  }

  static let byLanguage: [String: DataMoveWords] = [
    "vi": DataMoveWords(
      moved: "Dữ liệu của bạn đã được chép sang bản này",
      movedMeaning:
        "Bản brainrot này lưu dữ liệu ở chỗ mới. Mọi thứ của bản cũ đã được chép sang.\n\nmacOS sẽ hỏi lại các quyền, trước hết là quyền điều khiển System Events. Thiếu quyền đó, app không ghi được gì.\n\nDữ liệu của bản cũ vẫn còn ở:\n{places}\n\nNếu máy còn app brainrot cũ, hãy chuyển nó vào Thùng rác, để hai bản không cùng ghi.",
      both: "Máy này còn dữ liệu của bản brainrot cũ",
      bothMeaning:
        "Bản này đã có dữ liệu riêng nên không chép gì đè lên. Dữ liệu cũ vẫn còn nguyên ở:\n{places}\n\nREADME của dự án có hướng dẫn cách dùng dữ liệu cũ. App sẽ không nhắc lại điều này.",
      stays: "App brainrot cũ vẫn đang mở",
      staysMeaning:
        "Bản này cần chép dữ liệu của app cũ, nhưng app cũ chưa thoát. Chưa có gì được chép hay thay đổi.\n\nHãy thoát app cũ từ thanh menu, rồi mở lại bản này.",
      failed: "Chưa chép được dữ liệu của bạn",
      failedMeaning:
        "Không mất gì cả. Dữ liệu của bản cũ vẫn còn nguyên ở:\n{places}\n\nBạn có thể thử lại ngay, hoặc thoát và mở lại app sau. Nếu vẫn không được, README của dự án có hướng dẫn cách xử lý.",
      diskFull: "Ổ đĩa đã đầy. Hãy giải phóng một ít chỗ trống.",
      cannotRead: "Không đọc được mục này:\n{path}",
      notStored: "macOS chưa lưu được dữ liệu xuống ổ đĩa. Có thể ổ đĩa đã đầy.",
      busy: "Một bản brainrot khác cũng đang chép dữ liệu và chưa xong.",
      other: "Có lỗi khi chép: {detail}.",
      goOn: "Tiếp tục",
      tryAgain: "Thử lại",
      quit: "Thoát"),
    "en": DataMoveWords(
      moved: "Your data has been copied to this version",
      movedMeaning:
        "This version of brainrot keeps its data in a new place. Everything from the old version was copied there.\n\nmacOS will ask for the permissions again, first of all for controlling System Events. Without that one, nothing is recorded.\n\nThe old copy of the data is still in:\n{places}\n\nIf the old brainrot app is still on this Mac, move it to the Trash, so that the two don't both record.",
      both: "This Mac still has data of the old brainrot",
      bothMeaning:
        "This version already has data of its own, so nothing was copied over it. The old data is untouched in:\n{places}\n\nThe README of the project says how to use the old data instead. The app won't mention this again.",
      stays: "The old brainrot app is still open",
      staysMeaning:
        "This version needs to copy the data of the old app, but the old app didn't quit. Nothing was copied or changed.\n\nQuit the old app from the menu bar, then open this one again.",
      failed: "Your data couldn't be copied",
      failedMeaning:
        "Nothing is lost. The data of the old version is untouched in:\n{places}\n\nYou can try again now, or quit and open the app later. If it keeps failing, the README of the project says what to do.",
      diskFull: "The disk is full. Free up some space.",
      cannotRead: "This item can't be read:\n{path}",
      notStored: "macOS couldn't store the data on the disk. The disk may be full.",
      busy: "Another copy of this app is copying the data too, and isn't done yet.",
      other: "Copying failed: {detail}.",
      goOn: "Continue",
      tryAgain: "Try again",
      quit: "Quit"),
    "ja": DataMoveWords(
      moved: "データをこのバージョンにコピーしました",
      movedMeaning:
        "このバージョンのbrainrotは、データを新しい場所に保存します。古いバージョンのデータはすべてコピーしました。\n\nmacOSがアクセス権をもう一度確認します。最初はSystem Eventsの制御です。これを許可しないと、何も記録されません。\n\n古いデータは次の場所に残っています：\n{places}\n\n古いbrainrotのアプリがこのMacに残っている場合は、ゴミ箱に入れてください。残しておくと、両方が記録します。",
      both: "このMacに古いbrainrotのデータがあります",
      bothMeaning:
        "このバージョンにはすでにデータがあるため、上書きコピーはしていません。古いデータは次の場所にそのまま残っています：\n{places}\n\n古いデータを使う方法は、プロジェクトのREADMEにあります。このお知らせは今回だけです。",
      stays: "古いbrainrotのアプリが開いたままです",
      staysMeaning:
        "古いアプリのデータをコピーする必要がありますが、古いアプリが終了しませんでした。コピーも変更もしていません。\n\nメニューバーから古いアプリを終了して、このアプリをもう一度開いてください。",
      failed: "データをコピーできませんでした",
      failedMeaning:
        "失われたデータはありません。古いバージョンのデータは次の場所にそのまま残っています：\n{places}\n\n今すぐ再試行するか、終了して後でもう一度開いてください。それでもできない場合の対処方法は、プロジェクトのREADMEにあります。",
      diskFull: "ディスクがいっぱいです。空きを増やしてください。",
      cannotRead: "次の項目を読み込めません：\n{path}",
      notStored: "macOSがデータをディスクに保存できませんでした。ディスクがいっぱいの可能性があります。",
      busy: "このアプリがもう1つ開いていて、データをコピーしています。まだ終わっていません。",
      other: "コピー中にエラーが発生しました：{detail}",
      goOn: "続ける",
      tryAgain: "再試行",
      quit: "終了"),
    "ru": DataMoveWords(
      moved: "Ваши данные скопированы в эту версию",
      movedMeaning:
        "Эта версия brainrot хранит данные в новом месте. Всё из старой версии скопировано туда.\n\nmacOS снова спросит о разрешениях, прежде всего об управлении System Events. Без него ничего не записывается.\n\nСтарая копия данных осталась здесь:\n{places}\n\nЕсли старое приложение brainrot ещё есть на этом Mac, переместите его в Корзину, чтобы не записывали оба сразу.",
      both: "На этом Mac остались данные старого brainrot",
      bothMeaning:
        "В этой версии уже есть свои данные, поэтому поверх них ничего не скопировано. Старые данные не тронуты и лежат здесь:\n{places}\n\nКак перейти на старые данные, написано в README проекта. Больше приложение об этом не напомнит.",
      stays: "Старое приложение brainrot ещё открыто",
      staysMeaning:
        "Этой версии нужно скопировать данные старого приложения, но оно не завершило работу. Ничего не скопировано и не изменено.\n\nЗавершите старое приложение из строки меню и откройте это снова.",
      failed: "Не удалось скопировать ваши данные",
      failedMeaning:
        "Ничего не потеряно. Данные старой версии не тронуты и лежат здесь:\n{places}\n\nМожно повторить попытку сейчас или завершить работу и открыть приложение позже. Если снова не получится, посмотрите README проекта: там написано, что делать.",
      diskFull: "Диск заполнен. Освободите немного места.",
      cannotRead: "Не удаётся прочитать этот объект:\n{path}",
      notStored: "macOS не удалось сохранить данные на диск. Возможно, он заполнен.",
      busy: "Данные уже копирует другая копия этого приложения, и она ещё не закончила.",
      other: "Ошибка при копировании: {detail}.",
      goOn: "Продолжить",
      tryAgain: "Повторить",
      quit: "Завершить"),
  ]
}
