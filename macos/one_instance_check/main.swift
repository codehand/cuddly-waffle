import AppKit

/// Checks OneInstance outside the app.
///
///   ./check.sh
///
/// Each copy of the app is a process of its own: this program starts itself.
/// The files are in a temporary folder and the ids made up, so nothing here
/// meets the real app. The dialogs are not here: a copy answers each question
/// as it was told to, and says what it was asked.

// Of the app, for OneInstanceAtStart. Only its words are tried here.
final class AppBridge {
  static let shared = AppBridge()
  func showMainWindow() {}
}
final class MainFlutterWindow: NSWindow {}

// MARK: One copy of the app

/// race <id> <folder>: takes part again and again, each time at the moment
/// that it is given, and says what came of it. Starting a process takes far
/// longer than what is tried here.
if CommandLine.arguments.count > 1, CommandLine.arguments[1] == "race" {
  let (id, folder) = (CommandLine.arguments[2], CommandLine.arguments[3])
  setvbuf(stdout, nil, _IOLBF, 0)
  print("ready")
  var round = 0
  // Until the next round: the one that runs keeps its lock.
  var kept: OneInstance?
  while let begin = readLine().flatMap(Double.init) {
    round += 1
    let one = OneInstance(
      id: "\(id).\(round)", file: "\(folder)/\(round)",
      me: .init(pid: getpid(), version: "2.0", build: "1", path: "", started: 0))
    kept = one
    one.patience = 2
    var isShown = false
    one.show = { isShown = true }
    while Date().timeIntervalSince1970 < begin - 0.01 { usleep(1_000) }
    while Date().timeIntervalSince1970 < begin {}
    if one.run() == .quit {
      print("quits")
      continue
    }
    let start = Date()
    while !isShown, -start.timeIntervalSinceNow < 2.5 {
      RunLoop.main.run(mode: .default, before: Date() + 0.01)
    }
    print(isShown ? "runs, asked to show itself" : "runs")
  }
  withExtendedLifetime(kept) {}
  exit(0)
}

/// app <id> <file> <version> <begin> <answers, y or n> <how>...
if CommandLine.arguments.count > 1 {
  let given = CommandLine.arguments
  let how = Set(given[7...])
  let id = given[2]
  func say(_ text: String) { FileHandle.standardOutput.write(Data((text + "\n").utf8)) }
  let one = OneInstance(
    id: id, file: given[3],
    me: OneInstance.Copy(
      pid: getpid(), version: given[4], build: "1", path: "/made up/\(given[4])",
      started: Date().timeIntervalSince1970 * 1000))
  var answers = Array(given[6])
  func stored(_ key: String) -> String? {
    CFPreferencesAppSynchronize(id as CFString)
    return CFPreferencesCopyAppValue(key as CFString, id as CFString) as? String
  }
  func store(_ key: String, _ value: String) {
    CFPreferencesSetAppValue(key as CFString, value as CFString, id as CFString)
    CFPreferencesAppSynchronize(id as CFString)
  }
  one.ask = { question in
    switch question {
    case .otherVersion(let other): say("other \(other.version) \(other.path)")
    case .focusSession(let other): say("session \(other.version)")
    case .noAnswer: say("no answer")
    }
    // Somebody takes a moment to click, and things happen in it.
    if how.contains("slowly") { usleep(700_000) }
    if how.contains("hesitates") { sleep(3) }
    return answers.isEmpty ? false : answers.removeFirst() == "y"
  }
  one.quit = { kill($0, SIGTERM) }
  one.focusSessions = { stored("sessions") }
  one.show = { say("shown") }
  if how.contains("impatient") { (one.patience, one.patienceForQuitting) = (0.6, 0.6) }
  let opened = Date()
  one.isThisApp = { pid in
    // As macOS, which may not know yet what was opened just now.
    if how.contains("early"), -opened.timeIntervalSinceNow < 0.8 { return false }
    var path = [CChar](repeating: 0, count: 4096)
    proc_pidpath(pid, &path, 4096)
    return (String(cString: path) as NSString).lastPathComponent
      == (CommandLine.arguments[0] as NSString).lastPathComponent
  }
  // Asked to quit, it stores first, as the app does.
  signal(SIGTERM, SIG_IGN)
  let asked = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
  asked.setEventHandler {
    say("asked to quit")
    if how.contains("stays") { return }
    one.stopAnswering()
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
      store("records", (stored("records") ?? "") + "+ of \(given[4])")
      exit(0)
    }
  }
  asked.resume()
  // Read before, so that something old could be remembered.
  _ = stored("records")
  while Date().timeIntervalSince1970 < Double(given[5])! { usleep(200) }
  if one.run() == .quit {
    say("quits")
    exit(0)
  }
  say("runs with \(stored("records") ?? "nothing")")
  if how.contains("helper") {
    // A program that it started, and that is still there after it.
    var pid: pid_t = 0
    var arguments: [UnsafeMutablePointer<CChar>?] = [
      strdup("sleep"), strdup("3"), nil,
    ]
    posix_spawn(&pid, "/bin/sleep", nil, nil, &arguments, environ)
    say("started")
  }
  if how.contains("hangs") { while true { sleep(1) } }
  RunLoop.main.run(until: Date() + 60)
  exit(0)
}

// MARK: Reports

var (problems, checked) = (0, 0)
func check(_ isRight: Bool, _ what: String) {
  checked += 1
  if isRight { return }
  problems += 1
  print("  WRONG: \(what)")
}

/// A started copy, and what it says.
final class App {
  let process = Process()
  private let lock = NSLock()
  private var text = ""
  var lines: [String] {
    lock.lock()
    defer { lock.unlock() }
    return text.split(separator: "\n").map(String.init)
  }
  var pid: pid_t { process.processIdentifier }
  var isThere: Bool { process.isRunning }

  /// Until it has said a line that begins so.
  func says(_ line: String, within seconds: TimeInterval = 8) -> Bool {
    let start = Date()
    while !lines.contains(where: { $0.hasPrefix(line) }) {
      if -start.timeIntervalSinceNow > seconds { return false }
      usleep(5_000)
    }
    return true
  }

  func ends(within seconds: TimeInterval = 8) -> Bool {
    let start = Date()
    while process.isRunning {
      if -start.timeIntervalSinceNow > seconds { return false }
      usleep(5_000)
    }
    return true
  }

  func kill() {
    if process.isRunning { Darwin.kill(pid, SIGKILL) }
    process.waitUntilExit()
  }

  init(_ mac: Mac, _ version: String, at begin: Double, _ answers: String, _ how: [String]) {
    process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
    process.arguments =
      ["app", mac.id, mac.file, version, "\(begin)", answers] + how
    let output = Pipe()
    process.standardOutput = output
    output.fileHandleForReading.readabilityHandler = { [weak self] handle in
      let data = handle.availableData
      if data.isEmpty { return handle.readabilityHandler = nil }
      guard let self else { return }
      self.lock.lock()
      self.text += String(decoding: data, as: UTF8.self)
      self.lock.unlock()
    }
    try! process.run()
  }
}

/// A made-up Mac: one file, one id, and the copies that were opened.
final class Mac {
  let folder = NSTemporaryDirectory() + "one-instance-check-" + UUID().uuidString
  let id = "org.example.one-instance-check-\(UUID().uuidString)"
  var file: String { "\(folder)/\(id).lock" }
  var apps: [App] = []

  init() {
    try! FileManager.default.createDirectory(
      atPath: folder, withIntermediateDirectories: true)
  }

  @discardableResult
  func open(
    _ version: String = "2.0", at begin: Double = 0, answers: String = "",
    _ how: String...
  ) -> App {
    let app = App(self, version, at: begin, answers, how)
    apps.append(app)
    return app
  }

  func store(_ key: String, _ value: String?) {
    CFPreferencesSetAppValue(
      key as CFString, value as CFString?, id as CFString)
    CFPreferencesAppSynchronize(id as CFString)
  }

  func session(_ state: String, after seconds: TimeInterval) {
    let start = Int((Date().timeIntervalSince1970 + seconds) * 1000)
    store("sessions", "[{\"state\": \"\(state)\", \"startTime\": \(start)}]")
  }

  func clean() {
    apps.forEach { $0.kill() }
    chmod(folder, 0o700)
    try? FileManager.default.removeItem(atPath: folder)
    let preferences = NSHomeDirectory() + "/Library/Preferences/\(id).plist"
    guard FileManager.default.fileExists(atPath: preferences) else { return }
    store("sessions", nil)
    store("records", nil)
    used.append(preferences)
  }
}

/// macOS writes the emptied preferences once more, so these go at the end.
var used: [String] = []

var tests: [(title: String, body: (Mac) throws -> Void)] = []
func test(_ title: String, _ body: @escaping (Mac) throws -> Void) {
  tests.append((title, body))
}

// MARK: The cases

test("one alone") { mac in
  check(mac.open().says("runs"), "it runs")
  check(FileManager.default.fileExists(atPath: mac.file), "and has the file")
}

test("the same version, opened later") { mac in
  let first = mac.open()
  check(first.says("runs"), "the first one runs")
  for _ in 1...3 {
    let later = mac.open()
    check(later.ends(within: 3), "the later one quits by itself")
    check(later.lines == ["quits"], "and asks nothing: \(later.lines)")
  }
  check(first.lines.filter { $0 == "shown" }.count == 3, "the first shows itself each time")
  check(first.isThere, "and stays")
}

test("two at the same moment") { mac in
  // Less than a millisecond decides, so many times.
  let two = (0..<2).map { _ -> (process: Process, input: FileHandle, output: FileHandle) in
    let (process, input, output) = (Process(), Pipe(), Pipe())
    process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
    process.arguments = ["race", mac.id, mac.folder]
    process.standardInput = input
    process.standardOutput = output
    try! process.run()
    return (process, input.fileHandleForWriting, output.fileHandleForReading)
  }
  func line(_ output: FileHandle) -> String {
    var line = Data()
    while true {
      let byte = output.readData(ofLength: 1)
      if byte.isEmpty || byte == Data("\n".utf8) { break }
      line += byte
    }
    return String(decoding: line, as: UTF8.self)
  }
  two.forEach { _ = line($0.output) }
  for round in 1...200 {
    let begin = Date().timeIntervalSince1970 + 0.02
    two.forEach { $0.input.write(Data("\(begin)\n".utf8)) }
    let said = two.map { line($0.output) }.sorted()
    check(
      said == ["quits", "runs, asked to show itself"],
      "round \(round): one runs, not \(said)")
    // Without a guard each round takes seconds.
    if problems > 4 { break }
  }
  two.forEach { $0.input.closeFile() }
  two.forEach { $0.process.waitUntilExit() }
}

for (other, count) in [("2.0", 8), ("2.1", 8)] {
  test("2.0 and \(other) started at the same moment") { _ in
    // The whole way, until one process is gone.
    for round in 1...count {
      let mac = Mac()
      let begin = Date().timeIntervalSince1970 + 0.4
      let two = [
        mac.open("2.0", at: begin, answers: "y"), mac.open(other, at: begin, answers: "y"),
      ]
      let start = Date()
      while two.allSatisfy(\.isThere), -start.timeIntervalSinceNow < 6 { usleep(5_000) }
      let stays = two.filter(\.isThere)
      check(stays.count == 1, "round \(round): one is there, not \(stays.count)")
      check(
        stays.first?.says("runs with " + (other == "2.0" ? "nothing" : "+ of")) == true,
        "round \(round): it runs, with the records")
      mac.clean()
    }
  }
}

test("killed while it holds the lock") { mac in
  for round in 1...5 {
    let first = mac.open()
    check(first.says("runs", within: 3), "round \(round): it runs, whatever is in the file")
    first.kill()
  }
}

test("killed, with a program of its own still there") { mac in
  let first = mac.open("2.0", "helper")
  check(first.says("started"), "it runs")
  first.kill()
  check(mac.open().says("runs", within: 1.5), "the next one runs at once")
}

test("killed while another one waits for its answer") { mac in
  let first = mac.open("2.0", "hangs")
  check(first.says("runs"), "it runs")
  let later = mac.open()
  usleep(500_000)
  check(later.isThere && later.lines.isEmpty, "the later one waits")
  first.kill()
  check(later.says("runs", within: 2), "and goes on")
}

test("opened again while it is quitting") { mac in
  let first = mac.open()
  check(first.says("runs"), "it runs")
  kill(first.pid, SIGTERM)
  check(first.says("asked to quit"), "it is quitting")
  let later = mac.open()
  check(later.says("runs with + of 2.0", within: 3), "the later one goes on, with the records")
  check(!first.lines.contains("shown"), "nobody was told that it stays")
}

test("the same version hangs") { mac in
  let first = mac.open("2.0", "hangs")
  check(first.says("runs"), "it runs")
  let later = mac.open("2.0", answers: "yn", "impatient")
  check(later.ends(), "the later one ends")
  check(later.lines == ["no answer", "no answer", "quits"], "it says so: \(later.lines)")
  check(first.isThere, "and nobody is killed")
}

test("another version: this one instead") { mac in
  mac.store("records", "before")
  let first = mac.open("1.9")
  check(first.says("runs with before"), "it runs")
  let later = mac.open("2.0", answers: "y")
  check(later.says("runs"), "the later one goes on")
  check(
    later.lines == ["other 1.9 /made up/1.9", "runs with before+ of 1.9"],
    "it was asked about the right one, and has what that stored last: \(later.lines)")
  check(!first.isThere, "the first one is gone")
  // The file is about the new one now.
  let third = mac.open("2.1", answers: "n")
  check(third.says("other 2.0 /made up/2.0"), "the next one names the new one")
}

test("another version: the open one stays") { mac in
  let first = mac.open("1.9")
  check(first.says("runs"), "it runs")
  let later = mac.open("2.0", answers: "n")
  check(later.ends(), "the later one ends")
  check(later.lines == ["other 1.9 /made up/1.9", "quits"], "after asking: \(later.lines)")
  check(first.lines.suffix(1) == ["shown"], "the first shows itself, and was not asked to quit")
}

test("another version does not quit") { mac in
  let first = mac.open("1.9", "stays")
  check(first.says("runs"), "it runs")
  let later = mac.open("2.0", answers: "yyn", "impatient")
  check(later.ends(), "the later one ends")
  check(
    later.lines == ["other 1.9 /made up/1.9", "no answer", "no answer", "quits"],
    "it tries again without the first question: \(later.lines)")
  check(first.lines.filter { $0 == "asked to quit" }.count == 2, "it asked twice")
  check(first.isThere, "and nobody is killed")
}

test("another version, in a focus session") { mac in
  let first = mac.open("1.9")
  check(first.says("runs"), "it runs")
  for state in ["active", "paused"] {
    mac.session(state, after: 0)
    let later = mac.open("2.0", answers: "y")
    check(later.ends(), "\(state): the later one ends")
    check(later.lines == ["session 1.9", "quits"], "\(state): it says why: \(later.lines)")
  }
  check(!first.lines.contains("asked to quit"), "the session goes on")
}

test("a session that begins while the question is there") { mac in
  let first = mac.open("1.9")
  check(first.says("runs"), "it runs")
  let later = mac.open("2.0", answers: "yy", "slowly")
  check(later.says("other"), "it asks")
  mac.session("active", after: 0)
  check(later.ends(), "the later one ends")
  check(later.lines.dropFirst() == ["session 1.9", "quits"], "it says why: \(later.lines)")
  check(!first.lines.contains("asked to quit"), "the session goes on")
}

test("a session from before, or one that is over") { mac in
  mac.session("active", after: -60)
  check(mac.open("1.9").says("runs"), "it runs")
  let later = mac.open("2.0", answers: "y")
  check(later.says("runs"), "one from before the start does not count: \(later.lines)")
  mac.session("completed", after: 0)
  check(mac.open("2.1", answers: "y").says("runs"), "nor one that is over")
}

test("it ends by itself while the question is there") { mac in
  let first = mac.open("1.9")
  check(first.says("runs"), "it runs")
  let later = mac.open("2.0", answers: "n", "slowly")
  check(later.says("other"), "it asks")
  first.kill()
  check(later.says("runs"), "the later one goes on, so that one runs: \(later.lines)")
}

test("no lock can be had") { mac in
  chmod(mac.folder, 0o500)
  check(mac.open().says("runs"), "it runs all the same")
  check(mac.open().says("runs"), "and so does another one")
}

test("a file that may only be read") { mac in
  FileManager.default.createFile(atPath: mac.file, contents: Data())
  chmod(mac.file, 0o400)
  let first = mac.open()
  check(first.says("runs"), "it runs")
  let later = mac.open("2.0", answers: "n")
  check(later.ends(), "the later one ends")
  check(later.lines == ["no answer", "quits"], "it cannot say by whom: \(later.lines)")
}

test("damaged words in the file") { mac in
  for text in ["", "{\"pid\": ", "{{{{{", String(repeating: "x", count: 5000)] {
    try Data(text.utf8).write(to: URL(fileURLWithPath: mac.file))
    let first = mac.open()
    check(first.says("runs"), "it runs")
    check(mac.open().ends(within: 3), "and is found")
    check(first.lines.contains("shown"), "and shows itself")
    first.kill()
  }
}

test("a file about a dead one") { mac in
  // Its successor has the lock, and could not write who it is.
  let text = "{\"pid\": 99999999, \"version\": \"1.0\", \"build\": \"1\", \"path\": \"/\", \"started\": 0}"
  try Data(text.utf8).write(to: URL(fileURLWithPath: mac.file))
  chmod(mac.file, 0o400)
  check(mac.open().says("runs"), "it runs")
  let later = mac.open("2.0", answers: "n")
  check(later.ends(), "the later one ends")
  check(later.lines == ["no answer", "quits"], "it does not name the dead one: \(later.lines)")
}

/// Another app that has the number `pid` of the file.
func leave(_ pid: pid_t, _ version: String, in mac: Mac) throws {
  let text = "{\"pid\": \(pid), \"version\": \"\(version)\", \"build\": \"1\", \"path\": \"/\", \"started\": 0}"
  chmod(mac.file, 0o600)
  try Data(text.utf8).write(to: URL(fileURLWithPath: mac.file))
  chmod(mac.file, 0o400)
}

test("the number in the file is that of another app") { mac in
  let stranger = Process()
  stranger.executableURL = URL(fileURLWithPath: "/bin/sleep")
  stranger.arguments = ["60"]
  try stranger.run()
  defer { stranger.terminate() }
  for version in ["1.0", "2.0"] {
    try leave(stranger.processIdentifier, version, in: mac)
    let first = mac.open()
    check(first.says("runs"), "it runs")
    let later = mac.open("2.0", answers: "yn", "impatient")
    check(later.ends(), "the later one ends")
    check(later.lines == ["no answer", "no answer", "quits"], "\(version): not named: \(later.lines)")
    check(stranger.isRunning, "\(version): and the other app was not asked to quit")
    first.kill()
  }
}

test("the number is lost while the question is there") { mac in
  let first = mac.open("1.9")
  check(first.says("runs"), "it runs")
  let later = mac.open("2.0", answers: "yn", "hesitates")
  check(later.says("other"), "it asks")
  first.kill()
  // Its successor cannot write its own.
  chmod(mac.file, 0o400)
  check(mac.open("1.9").says("runs", within: 2.5), "the next one runs before the click")
  check(later.says("no answer", within: 8), "nobody is waited for: \(later.lines)")
}

test("the other one is not known yet") { mac in
  let first = mac.open()
  check(first.says("runs"), "it runs")
  let later = mac.open("2.0", "early")
  check(later.ends(), "the later one ends")
  check(later.lines == ["quits"], "without a question: \(later.lines)")
  check(first.lines.contains("shown"), "and the first shows itself")
}

test("the running one is not meant") { mac in
  let first = mac.open()
  check(first.says("runs"), "it runs")
  DistributedNotificationCenter.default().postNotificationName(
    .init("\(mac.id).show"), object: "\(first.pid + 1) 1", userInfo: nil,
    options: .deliverImmediately)
  usleep(400_000)
  check(!first.lines.contains("shown"), "it does not show itself")
}

test("another id") { mac in
  check(mac.open().says("runs"), "it runs")
  let other = Mac()
  check(other.open().says("runs"), "and does not keep that one out")
  other.clean()
}

test("the dialogs in every language") { _ in
  let languages = OneInstanceWords.byLanguage
  check(Set(languages.keys) == Set(MenuWords.byLanguage.keys), "all of the app")
  let (this, open) = ("{this}", "{open}")
  let wanted = [
    "otherMeaning": [open, "{openPlace}", this, "{thisPlace}"],
    "sessionMeaning": [open, "{openPlace}", this, this],
    "change": [this], "keep": [open],
  ]
  var texts: [String: String] = [:]
  for (language, words) in languages.sorted(by: { $0.key < $1.key }) {
    for (label, value) in Mirror(reflecting: words).children {
      let (label, text) = (label!, value as! String)
      check(texts[text] == nil, "\(language).\(label) is also \(texts[text] ?? "")")
      texts[text] = "\(language).\(label)"
      let found = text.split(separator: "{", omittingEmptySubsequences: false).dropFirst()
        .map { "{" + $0.prefix { $0 != "}" } + "}" }
      check(found.sorted() == (wanted[label] ?? []).sorted(), "\(language).\(label) has \(found)")
    }
  }
  let words = languages["en"]!
  func copy(_ version: String, _ build: String, _ path: String) -> OneInstance.Copy {
    .init(pid: 1, version: version, build: build, path: path, started: 0)
  }
  let (a, b) = (copy("2.0", "7", NSHomeDirectory() + "/Downloads/a.app"), copy("1.9", "6", "/b.app"))
  check(words.fill("{this} {thisPlace} {open} {openPlace}", a, b)
    == "2.0 ~/Downloads/a.app 1.9 /b.app", "versions and places")
  check(words.fill("{this} {open}", a, copy("2.0", "6", "")) == "2.0 (7) 2.0 (6)",
    "the build when only that differs")
}

test("which version is newer") { _ in
  func copy(_ version: String, _ build: String) -> OneInstance.Copy {
    .init(pid: 1, version: version, build: build, path: "", started: 0)
  }
  check(copy("1.0.10", "1").isNewer(than: copy("1.0.9", "7")), "10 after 9")
  check(copy("1.0.1", "10").isNewer(than: copy("1.0.1", "9")), "then the build")
  check(!copy("1.0.1", "1").isNewer(than: copy("1.0.1", "1")), "not than itself")
  check(!copy("1.0.1", "2").isSameVersion(as: copy("1.0.1", "1")), "the build counts")
}

// MARK: Running them

setvbuf(stdout, nil, _IOLBF, 0)
// CHECK_ONLY=<part of a title> runs only those, for guards.py.
if let part = ProcessInfo.processInfo.environment["CHECK_ONLY"] {
  tests = tests.filter { $0.title.contains(part) }
  precondition(!tests.isEmpty, "no such case")
}
for test in tests {
  print(test.title)
  let mac = Mac()
  do { try test.body(mac) } catch { check(false, "\(error)") }
  mac.clean()
}
for file in used {
  let start = Date()
  while let left = NSDictionary(contentsOfFile: file), left.count > 0,
    -start.timeIntervalSinceNow < 20
  { usleep(50_000) }
  try? FileManager.default.removeItem(atPath: file)
}
print(problems == 0 ? "\(checked) checks, all right" : "\(problems) of \(checked) WRONG")
exit(problems == 0 ? 0 : 1)
