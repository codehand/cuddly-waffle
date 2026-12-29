import Foundation

/// Decides which copy of the app runs when more than one is opened.
///
/// macOS keeps one app from being opened twice, but not two copies of it in
/// different places. Both would keep the records in memory and write over
/// what the other has stored.
///
/// - Whoever holds the lock on `file` runs. It is held until the process
///   ends, and macOS lets go of it then, also after a crash. What macOS says
///   about running apps decides nothing: of two opened at the same moment,
///   each would see the other, and both would quit.
/// - Without a lock, because the file cannot be made or its disk knows none,
///   the app goes on alone. Two copies are rare, and an app that never opens
///   would be worse.
/// - The one that runs writes into the file who it is, and shows its window
///   when another one asks. It answers, so whoever asked knows that somebody
///   is there: one that is just quitting does not, and then the other waits
///   for the lock and goes on in its place.
/// - The file stays when the app ends. If it were deleted, one copy could
///   lock the file that is gone and another one a new one.
///
/// Free of AppKit and Flutter, with everything it uses as a parameter:
/// test/one_instance_test.dart runs it in real processes on made-up files.
/// OneInstanceAtStart has the dialogs.
final class OneInstance {
  /// What the running one writes into the file.
  struct Copy: Codable, Equatable {
    var pid: pid_t
    var version: String
    var build: String
    var path: String
    /// In milliseconds since 1970, as Dart stores its times.
    var started: Double

    func isSameVersion(as other: Copy) -> Bool {
      version == other.version && build == other.build
    }

    func isNewer(than other: Copy) -> Bool {
      let byVersion = version.compare(other.version, options: .numeric)
      if byVersion != .orderedSame { return byVersion == .orderedDescending }
      return build.compare(other.build, options: .numeric) == .orderedDescending
    }
  }

  enum Outcome {
    /// This one runs.
    case goOn
    /// The other one does.
    case quit
  }

  enum Question: Equatable {
    /// Another version runs. Yes: it shall quit, and this one goes on.
    case otherVersion(Copy)
    /// The same, but quitting would break off a focus session. The answer
    /// changes nothing.
    case focusSession(Copy)
    /// It runs, but does not answer or does not quit. Yes: try again.
    case noAnswer
  }

  private enum Turn {
    case mine
    /// By whom; nil while that one has not written it yet.
    case taken(Copy?)
    case noLock
  }

  let id: String
  let file: String
  let me: Copy

  var ask: (Question) -> Bool = { _ in false }
  /// Asks that process to quit. It stores its records then.
  var quit: (pid_t) -> Void = { _ in }
  /// `flutter.focus_sessions`, as it is stored now.
  var focusSessions: () -> String? = { nil }
  /// Shows the window of this one.
  var show: () -> Void = {}
  /// Before that process is asked to show itself.
  var makeWay: (pid_t) -> Void = { _ in }
  var isInFront: (pid_t) -> Bool = { _ in true }
  /// Whether that process runs and is this app, of whatever version. A number
  /// that was left in the file may long belong to somebody else.
  var isThisApp: (pid_t) -> Bool = { _ in true }

  /// The running one answers at once, unless it is copying the data of the
  /// old version or hangs. When it is quitting, it takes up to five seconds.
  var patience: TimeInterval = 10
  /// As in DataMoveAtStart.
  var patienceForQuitting: TimeInterval = 15

  private var held: Int32 = -1
  private var isAnswering = true
  private var answer: String?
  private let center = DistributedNotificationCenter.default()
  private var observers: [Hearer] = []

  init(id: String, file: String, me: Copy) {
    (self.id, self.file, self.me) = (id, file, me)
  }

  deinit {
    observers.forEach { center.removeObserver($0) }
    if held >= 0 { close(held) }
  }

  /// Comes back when it is clear which one runs; on the main thread, because
  /// macOS brings the notifications there.
  func run() -> Outcome {
    // First, so that nobody asks before this one can hear it.
    listen()
    // Who has already been asked to quit.
    var leaving: pid_t?
    while true {
      guard case .taken(let running) = take() else { return .goOn }
      guard let other = running else {
        // One that was opened at the same moment is known a little later.
        if wait(for: nil, 2) == .timeIsUp, !ask(.noAnswer) { return .quit }
        continue
      }
      if other.isSameVersion(as: me) {
        switch bringForward(other) {
        case .met: return .quit
        case .changed: continue
        case .timeIsUp: if !ask(.noAnswer) { return .quit }
        }
        continue
      }

      if hasSession(other) {
        _ = ask(.focusSession(other))
      } else if other.pid == leaving || ask(.otherVersion(other)) {
        // Meanwhile it may have ended by itself, or begun a session.
        if wait(for: other, 0) == .changed || hasSession(other) { continue }
        // And its number may belong to another app by now.
        if !isThisApp(other.pid) { continue }
        leaving = other.pid
        quit(other.pid)
        if wait(for: other, patienceForQuitting) == .timeIsUp, !ask(.noAnswer) {
          return .quit
        }
        continue
      }
      // It stays. When it has ended by itself, this one goes on after all.
      if bringForward(other) != .changed { return .quit }
    }
  }

  /// From the first moment of quitting. Whoever opens the app now waits for
  /// the lock instead of leaving everything to this one.
  func stopAnswering() { isAnswering = false }

  // MARK: The lock

  private func take() -> Turn {
    if held >= 0 { return .mine }
    var lock: Int32
    repeat {
      lock = open(file, O_RDWR | O_CREAT | O_CLOEXEC, 0o600)
    } while lock < 0 && errno == EINTR
    // Also when it may only be read.
    if lock < 0 { lock = open(file, O_RDONLY | O_CLOEXEC) }
    guard lock >= 0 else { return .noLock }
    while flock(lock, LOCK_EX | LOCK_NB) != 0 {
      if errno == EINTR { continue }
      let isTaken = errno == EWOULDBLOCK
      close(lock)
      return isTaken ? .taken(running()) : .noLock
    }
    held = lock
    if let data = try? JSONEncoder().encode(me) {
      // In this order nobody reads half of it as a whole.
      _ = data.withUnsafeBytes { pwrite(lock, $0.baseAddress, data.count, 0) }
      ftruncate(lock, off_t(data.count))
    }
    return .mine
  }

  /// Nil also for what an earlier one left there: one that may only read the
  /// file cannot write its own number into it.
  private func running() -> Copy? {
    guard let data = FileManager.default.contents(atPath: file),
      let copy = try? JSONDecoder().decode(Copy.self, from: data),
      isThisApp(copy.pid)
    else { return nil }
    return copy
  }

  private enum Waited { case met, changed, timeIsUp }

  /// Until `isMet`, or until `other` is no longer the one that runs. This one
  /// may have the lock then.
  private func wait(
    for other: Copy?, _ seconds: TimeInterval,
    until isMet: () -> Bool = { false }
  ) -> Waited {
    let start = Date()
    while true {
      if isMet() { return .met }
      guard case .taken(let now) = take() else { return .changed }
      if let now, now.pid != other?.pid { return .changed }
      if -start.timeIntervalSinceNow >= seconds { return .timeIsUp }
      RunLoop.main.run(mode: .default, before: Date() + 0.02)
      usleep(5_000)
    }
  }

  // MARK: Talking to the other one

  private var showName: Notification.Name { .init("\(id).show") }
  private var shownName: Notification.Name { .init("\(id).shown") }

  /// Everybody hears everything: the text says who is meant, and who asks.
  /// Delivered immediately, because macOS keeps notifications back while an
  /// app is not in front.
  private func listen() {
    guard observers.isEmpty else { return }
    let mine = "\(me.pid) "
    hear(showName) { [weak self] text in
      guard let self, self.isAnswering, text.hasPrefix(mine) else { return }
      self.show()
      self.post(self.shownName, text)
    }
    hear(shownName) { [weak self] text in self?.answer = text }
  }

  private func hear(
    _ name: Notification.Name, _ heard: @escaping (String) -> Void
  ) {
    let hearer = Hearer(heard)
    center.addObserver(
      hearer, selector: #selector(Hearer.hear), name: name, object: nil,
      suspensionBehavior: .deliverImmediately)
    observers.append(hearer)
  }

  private func post(_ name: Notification.Name, _ text: String) {
    center.postNotificationName(
      name, object: text, userInfo: nil, options: .deliverImmediately)
  }

  private final class Hearer: NSObject {
    let heard: (String) -> Void
    init(_ heard: @escaping (String) -> Void) { self.heard = heard }
    @objc func hear(_ notification: Notification) {
      if let text = notification.object as? String { heard(text) }
    }
  }

  /// `.met` when it has shown its window.
  private func bringForward(_ other: Copy) -> Waited {
    let text = "\(other.pid) \(me.pid)"
    answer = nil
    makeWay(other.pid)
    post(showName, text)
    let answered = wait(for: other, patience) { answer == text }
    guard answered == .met else { return answered }
    // This one is in front now. If it ended at once, macOS could pick any
    // app as the next one.
    return wait(for: other, 1) { isInFront(other.pid) } == .changed
      ? .changed : .met
  }

  // MARK: Focus sessions

  /// One that ran when the app was last quit stays "active" for good, so only
  /// those begun since the other one started count; as in stored_data.py.
  private func hasSession(_ other: Copy) -> Bool {
    guard let stored = focusSessions()?.data(using: .utf8),
      let sessions = try? JSONSerialization.jsonObject(with: stored)
        as? [[String: Any]]
    else { return false }
    return sessions.contains {
      ["active", "paused"].contains($0["state"] as? String)
        && ($0["startTime"] as? Double ?? 0) >= other.started
    }
  }
}
