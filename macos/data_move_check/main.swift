import AppKit
import CryptoKit

/// Checks DataMove outside the app, on made-up data.
///
///   ./check.sh
///
/// Preferences cannot be put into a made-up home: macOS keeps those of every
/// id in the real one. So each case has ids of its own that begin with
/// "org.example.", and removes them at the end. Nothing here knows the real
/// ids of the app. Everything else is in a temporary folder.
///
/// A copy that breaks off is tried for real: this program starts itself, and
/// that second process ends without any warning after the given step.

let files = FileManager.default
let lock = NSLock()

/// The cases wait for macOS to write preferences to the disk, up to ten
/// seconds each, so several run at once. Each has a thread and a report.
final class Report {
  var lines: [String]
  var problems = 0
  var checked = 0
  init(_ title: String) { lines = [title] }

  static var current: Report {
    Thread.current.threadDictionary["report"] as! Report
  }
}

func note(_ line: String) { Report.current.lines.append("  \(line)") }

func check(_ isRight: Bool, _ what: String) {
  Report.current.checked += 1
  if isRight { return }
  Report.current.problems += 1
  note("WRONG: \(what)")
}

/// One Mac with data under an old id.
final class World {
  let home: String
  let id = "org.example.data-move-check-\(UUID().uuidString)"
  var oldID: String { id + ".old" }
  var newID: String { id + ".new" }
  let preferences = NSHomeDirectory() + "/Library/Preferences"
  var support: String { home + "/Application Support" }
  var old: String { "\(support)/\(oldID)" }
  var new: String { "\(support)/\(newID)" }

  init() {
    home = NSTemporaryDirectory() + "data-move-check-" + UUID().uuidString
    try! files.createDirectory(atPath: support, withIntermediateDirectories: true)
  }

  func clean() {
    for id in [oldID, newID] {
      set(id, [:], removing: Array(values(id).keys))
    }
    run("/bin/chmod", ["-R", "u+rwX", home])
    try? files.removeItem(atPath: home)
  }

  /// macOS writes the emptied preferences once more, so this comes later.
  func cleanPreferences() {
    for id in [oldID, newID] {
      let file = "\(preferences)/\(id).plist"
      let start = Date()
      while let left = NSDictionary(contentsOfFile: file), left.count > 0,
        -start.timeIntervalSinceNow < 20
      { usleep(50_000) }
      try? files.removeItem(atPath: file)
    }
  }

  // Preferences

  func synchronize(_ id: String) {
    CFPreferencesSynchronize(
      id as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
  }

  func values(_ id: String) -> [String: Any] {
    synchronize(id)
    return CFPreferencesCopyMultiple(
      nil, id as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
      as? [String: Any] ?? [:]
  }

  func set(_ id: String, _ values: [String: Any], removing: [String] = []) {
    CFPreferencesSetMultiple(
      values as CFDictionary, removing as CFArray, id as CFString,
      kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    synchronize(id)
  }

  /// Without the mark.
  var newValues: [String: Any] {
    values(newID).filter { $0.key != DataMove.markKey }
  }
  var mark: [String: Any]? { values(newID)[DataMove.markKey] as? [String: Any] }
  var isUnfinished: Bool { files.fileExists(atPath: "\(support)/\(newID).moving") }
  var state: String? { mark?["state"] as? String }

  func sameValues() -> Bool {
    NSDictionary(dictionary: newValues).isEqual(to: values(oldID))
  }

  // Files

  func write(_ path: String, _ text: String) {
    try! files.createDirectory(
      atPath: (path as NSString).deletingLastPathComponent,
      withIntermediateDirectories: true)
    try! Data(text.utf8).write(to: URL(fileURLWithPath: path))
  }

  /// Every path under `folder` with what is in it, links as links; also when
  /// it was last written, on request.
  func contents(_ folder: String, dates: Bool = false) -> [String: String] {
    var found: [String: String] = [:]
    for path in (try? files.subpathsOfDirectory(atPath: folder)) ?? [] {
      let full = "\(folder)/\(path)"
      let attributes = try! files.attributesOfItem(atPath: full)
      switch attributes[.type] as? FileAttributeType {
      case .typeDirectory?: found[path] = "folder"
      case .typeSymbolicLink?:
        found[path] = "-> " + (try! files.destinationOfSymbolicLink(atPath: full))
      case .typeRegular?:
        // Large ones by their hash.
        let data = files.contents(atPath: full)
        found[path] = data.map {
          $0.count < 1000 ? $0.base64EncodedString() : "\(SHA256.hash(data: $0))"
        } ?? "unreadable"
      default: found[path] = "other"
      }
      if dates { found[path]! += " \(attributes[.modificationDate]!)" }
    }
    return found
  }

  func fill() {
    set(oldID, everyKind)
    fillFolder()
  }

  func fillFolder() {
    write("\(old)/background_apps/2026-12-01.json", "{\"a\": 1}")
    write("\(old)/background_apps/2026-12-01.heat.json", "[]")
    write("\(old)/volume.json", "{\"tên\": \"Dự án\"}")
    write("\(old)/.hidden", "")
  }

  var everyKind: [String: Any] {
    [
      "flutter.text": "\"Tiếng Việt, 日本語, ё\"",
      "flutter.whole": 9_007_199_254_740_993,
      "flutter.negative": -5,
      "flutter.fraction": 0.1,
      "flutter.yes": true,
      "flutter.list": ["a", "b", ""],
      "flutter.empty": "",
      "flutter.emptyList": [String](),
      "flutter.long": String(repeating: "x", count: 2_000_000),
      "date": Date(timeIntervalSinceReferenceDate: 700_000_000.25),
      "data": Data([0, 1, 255]),
      "nested": ["list": [1, ["deep": Date(timeIntervalSince1970: 0)]]],
    ]
  }

  // The move

  func move() -> DataMove {
    DataMove(
      oldID: oldID, newID: newID, support: support, preferences: preferences)
  }

  /// Runs the move in a process of its own that ends right after `step`.
  func breakOff(after step: DataMove.Step) {
    let code = run(
      CommandLine.arguments[0],
      ["break", oldID, newID, support, preferences, step.rawValue])
    check(code == 9, "the process ends after \(step), not with \(code)")
  }
}

@discardableResult
func run(_ program: String, _ arguments: [String]) -> Int32 {
  let process = Process()
  process.executableURL = URL(fileURLWithPath: program)
  process.arguments = arguments
  process.standardOutput = FileHandle.nullDevice
  process.standardError = FileHandle.nullDevice
  try! process.run()
  process.waitUntilExit()
  return process.terminationStatus
}

func name(_ outcome: DataMove.Outcome) -> String {
  switch outcome {
  case .nothingToDo: return "nothing"
  case .moved: return "moved"
  case .oldAppStays: return "stays"
  case .ownRecords: return "own"
  case .failed(.diskFull): return "disk full"
  case .failed(.cannotRead(let path)):
    return "cannot read \((path as NSString).lastPathComponent)"
  case .failed(.notStored): return "not stored"
  case .failed(.busy): return "busy"
  case .failed(.other(let what)): return "other: \(what)"
  }
}

func expect(_ outcome: DataMove.Outcome, _ expected: String) {
  check(name(outcome) == expected, "\(expected), and not \(name(outcome))")
}

/// Worlds that a case made besides its own, to be cleaned as well.
var worlds: [World] = []
func extra(_ world: World) {
  lock.lock()
  worlds.append(world)
  lock.unlock()
}

var tests: [(title: String, body: (World) throws -> Void)] = []

func test(_ title: String, _ body: @escaping (World) throws -> Void) {
  tests.append((title, body))
}

extension World {
  /// Runs `body`, then says whether the old data is as it was.
  func keepingOld(_ body: () throws -> Void) rethrows {
    let before = (values(oldID), contents(old, dates: true))
    try body()
    check(
      NSDictionary(dictionary: values(oldID)).isEqual(to: before.0),
      "the old preferences are as before")
    check(contents(old, dates: true) == before.1, "the old folder is as before")
  }

  func checkMoved() {
    check(sameValues(), "every value is there, and equal")
    check(contents(new) == contents(old), "every file is there, and equal")
    check(state == "moved", "marked")
    check(mark?["from"] as? String == oldID, "the mark has the old id")
    let at = mark?["at"] as? Date
    check(at.map { abs($0.timeIntervalSinceNow) < 60 } == true, "and the time")
    check(!isUnfinished, "no half copy is left")
  }

  func checkNothingMoved() {
    check(newValues.isEmpty, "no value is there")
    check(!files.fileExists(atPath: new), "no folder was made")
    check(!isUnfinished, "no half copy is left")
  }
}

if CommandLine.arguments.count > 1 {
  let given = CommandLine.arguments
  var move = DataMove(
    oldID: given[2], newID: given[3], support: given[4], preferences: given[5])
  if given[1] == "at" {
    // At the given moment, with an old app that takes a little to quit.
    let begin = Double(given[6])!
    move.quitOldApp = {
      usleep(UInt32.random(in: 0...15_000))
      return true
    }
    while Date().timeIntervalSince1970 < begin { usleep(200) }
    print(name(move.run()))
    exit(0)
  }
  move.after = { if $0.rawValue == given[6] { _exit(9) } }
  _ = move.run()
  exit(1)
}

test("an ordinary move") { world in
  world.fill()
  // What macOS itself may have stored for the new id stays.
  world.set(world.newID, ["AppleSomething": "kept"])
  world.keepingOld { expect(world.move().run(), "moved") }
  check(world.newValues["AppleSomething"] as? String == "kept", "kept")
  world.set(world.newID, [:], removing: ["AppleSomething"])
  world.checkMoved()
  let yes = world.newValues["flutter.yes"] as? NSNumber
  check(yes.map { CFGetTypeID($0) == CFBooleanGetTypeID() } == true, "true, not 1")

  // A second start does nothing, also when everything was deleted.
  world.set(
    world.newID, [:], removing: world.newValues.keys.map { $0 })
  try files.removeItem(atPath: world.new)
  world.keepingOld { expect(world.move().run(), "nothing") }
  world.checkNothingMoved()
}

for step in DataMove.Step.allCases {
  test("broken off after \(step), and started again") { world in
    world.fill()
    world.keepingOld { world.breakOff(after: step) }
    check(world.isUnfinished == (step != .done), "it can be seen")
    let isComplete = step == .stored || step == .done
    check(world.state == (isComplete ? "moved" : nil), "marked only when complete")
    if !isComplete {
      // It starts again from the old data as it is now.
      world.write("\(world.old)/volume.json", "later")
      try files.removeItem(atPath: "\(world.old)/background_apps/2026-12-01.json")
      world.set(world.oldID, ["flutter.text": "later"], removing: ["flutter.yes"])
    }
    world.keepingOld {
      expect(world.move().run(), isComplete ? "nothing" : "moved")
    }
    world.checkMoved()
  }
}

test("broken off, with half of the new preferences there") { world in
  world.fill()
  world.breakOff(after: .renamed)
  world.set(world.newID, ["flutter.gone": "in the old ones since"])
  world.keepingOld { expect(world.move().run(), "moved") }
  world.checkMoved()
}

test("own records without a mark: preferences") { world in
  world.fill()
  world.set(world.newID, ["flutter.text": "own"])
  world.keepingOld { expect(world.move().run(), "own") }
  check(world.newValues as NSDictionary == ["flutter.text": "own"], "not changed")
  check(world.mark == nil, "not marked, so the next start says it again")
  check(!files.fileExists(atPath: world.new), "no folder")
  world.move().keepOwnRecords()
  expect(world.move().run(), "nothing")
  check(world.newValues as NSDictionary == ["flutter.text": "own"], "not changed")
}

test("own records without a mark: a file") { world in
  world.fill()
  world.write("\(world.new)/volume.json", "own")
  world.keepingOld { expect(world.move().run(), "own") }
  check(files.contents(atPath: "\(world.new)/volume.json") == Data("own".utf8), "kept")
  check(world.newValues.isEmpty, "no value is there")
}

test("a new folder with nothing of the app in it") { world in
  world.fill()
  world.write("\(world.new)/.DS_Store", "Finder")
  world.keepingOld { expect(world.move().run(), "moved") }
  world.checkMoved()
}

extension World {
  /// Runs the move in two processes at once, and gives what each came to.
  func moveTwice() -> [String] {
    let begin = Date().timeIntervalSince1970 + 0.15
    let two = (0..<2).map { _ -> (Process, Pipe) in
      let (process, output) = (Process(), Pipe())
      process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
      process.arguments = ["at", oldID, newID, support, preferences, "\(begin)"]
      process.standardOutput = output
      try! process.run()
      return (process, output)
    }
    return two.map { process, output in
      let said = output.fileHandleForReading.readDataToEndOfFile()
      process.waitUntilExit()
      return String(decoding: said, as: UTF8.self)
        .trimmingCharacters(in: .whitespacesAndNewlines)
    }.sorted()
  }
}

test("two copies of the app opened at once") { _ in
  // A few milliseconds decide, so many times.
  for round in 1...40 {
    let world = World()
    extra(world)
    world.set(world.oldID, ["flutter.text": "a", "flutter.whole": round])
    world.fillFolder()
    let said = world.moveTwice()
    check(said == ["moved", "nothing"], "round \(round): one moves, not \(said)")
    world.checkMoved()
    world.clean()
  }
}

test("one waits while the other is in the middle of it") { world in
  world.fill()
  var one = world.move()
  let other = world.move()
  var said: DataMove.Outcome?
  let isDone = DispatchSemaphore(value: 0)
  one.after = { step in
    guard step == .copied else { return }
    DispatchQueue.global().async {
      said = other.run()
      isDone.signal()
    }
    usleep(300_000)
  }
  world.keepingOld { expect(one.run(), "moved") }
  isDone.wait()
  expect(said!, "nothing")
  world.checkMoved()
}

test("the other one gives up and changes nothing") { world in
  world.fill()
  var (one, other) = (world.move(), world.move())
  other.patienceForOther = 0.3
  let second = other
  one.after = { step in
    guard step == .copied else { return }
    let start = Date()
    expect(second.run(), "busy")
    check(-start.timeIntervalSinceNow < 3, "in time")
  }
  world.keepingOld { expect(one.run(), "moved") }
  world.checkMoved()
}

test("one fails while the other waits") { world in
  world.fill()
  var one = world.move()
  let other = world.move()
  var said: DataMove.Outcome?
  let isDone = DispatchSemaphore(value: 0)
  one.after = { step in
    guard step == .stored else { return }
    DispatchQueue.global().async {
      said = other.run()
      isDone.signal()
    }
    usleep(200_000)
    throw DataMove.Failure.notStored
  }
  expect(one.run(), "not stored")
  isDone.wait()
  expect(said!, "moved")
  world.checkMoved()
  // Its "Try again" finds that the other one has done it.
  one.after = { _ in }
  expect(one.run(), "nothing")
  world.checkMoved()
}

test("somebody new without an Application Support to lock") { world in
  try files.removeItem(atPath: world.support)
  expect(world.move().run(), "nothing")
}

// What README.md says to do about an item that can never be read.
for path in ["background_apps/2026-12-01.json", "background_apps"] {
  test("README: \(path) moved aside") { world in
    world.fill()
    let (item, aside) = ("\(world.old)/\(path)", "\(world.home)/aside")
    chmod(item, 0)
    expect(world.move().run(), "cannot read \((path as NSString).lastPathComponent)")
    run("/bin/chmod", ["-R", "u+rwX", item])
    check(run("/bin/mv", [item, aside]) == 0, "it can be moved")
    world.keepingOld { expect(world.move().run(), "moved") }
    world.checkMoved()
    check(!world.contents(world.new).isEmpty, "with the rest")
    check(files.fileExists(atPath: aside), "and it is still there")
  }
}

for isKnown in [true, false] {
  test("README: damaged preferences moved aside, "
    + (isKnown ? "macOS may have them" : "with a backup")
  ) { world in
    world.fillFolder()
    let file = "\(world.preferences)/\(world.oldID).plist"
    if isKnown { world.set(world.oldID, world.everyKind) }
    try Data("damaged {{{".utf8).write(to: URL(fileURLWithPath: file))
    expect(world.move().run(), "cannot read \(world.oldID).plist")
    check(run("/bin/mv", [file, "\(world.home)/aside"]) == 0, "it can be moved")
    // Whether macOS still has them in memory is not sure, so README says to
    // look, and to take the backup when it has not.
    let isThere = run("/usr/bin/defaults", ["read", world.oldID]) == 0
    note("macOS \(isThere ? "still has" : "does not have") them")
    if !isThere {
      let backup = "\(world.home)/data.plist"
      (world.everyKind as NSDictionary).write(toFile: backup, atomically: true)
      check(run("/usr/bin/defaults", ["import", world.oldID, backup]) == 0, "import")
    }
    world.keepingOld { expect(world.move().run(), "moved") }
    world.checkMoved()
    check(world.newValues.count == world.everyKind.count, "with all values")
  }
}

test("README: damaged preferences moved aside, no backup") { world in
  world.fillFolder()
  let file = "\(world.preferences)/\(world.oldID).plist"
  try Data("damaged {{{".utf8).write(to: URL(fileURLWithPath: file))
  expect(world.move().run(), "cannot read \(world.oldID).plist")
  run("/bin/mv", [file, "\(world.home)/aside"])
  world.keepingOld { expect(world.move().run(), "moved") }
  world.checkMoved()
  check(world.newValues.isEmpty, "only the folder")
}

for mode in [0o600, 0] as [mode_t] {
  test("a failure leaves the bad preferences where they are, mode \(mode)") { world in
    // Asked for the old id, macOS would take a damaged file away. The next
    // try would then find none and copy the rest as if that were all.
    world.fillFolder()
    let file = "\(world.preferences)/\(world.oldID).plist"
    let damaged = Data("damaged {{{".utf8)
    try damaged.write(to: URL(fileURLWithPath: file))
    chmod(file, mode)
    for _ in 1...3 {
      expect(world.move().run(), "cannot read \(world.oldID).plist")
      world.checkNothingMoved()
    }
    chmod(file, 0o600)
    check(files.contents(atPath: file) == damaged, "it is still there, as it was")
  }
}

test("the language when the old preferences are damaged, or not there") { world in
  let file = "\(world.preferences)/\(world.oldID).plist"
  func language() -> String? {
    world.move().oldValue(of: MenuWords.languageKey, unknown: "mac")
  }
  check(language() == nil, "no file: as before")
  try Data("damaged {{{".utf8).write(to: URL(fileURLWithPath: file))
  check(language() == "mac", "damaged: that of the Mac")
  ([MenuWords.languageKey: "\"ja\""] as NSDictionary)
    .write(toFile: file, atomically: true)
  chmod(file, 0)
  check(language() == "mac", "not readable: that of the Mac")
  chmod(file, 0o600)
  check(language() == "\"ja\"", "readable: the chosen one")
}

test("somebody who never had the old version") { world in
  expect(world.move().run(), "nothing")
  world.checkNothingMoved()
  // From then on the app has records, and an old copy may turn up.
  world.set(world.newID, ["flutter.text": "own"])
  expect(world.move().run(), "nothing")
  world.fill()
  expect(world.move().run(), "nothing")
}

test("an old folder with nothing in it, and preferences without a value") { world in
  world.write("\(world.old)/.DS_Store", "Finder")
  world.set(world.oldID, ["a": 1])
  world.set(world.oldID, [:], removing: ["a"])
  check(
    files.fileExists(atPath: "\(world.preferences)/\(world.oldID).plist"),
    "the file is there")
  expect(world.move().run(), "nothing")
  world.checkNothingMoved()
}

test("an old folder without preferences") { world in
  world.fillFolder()
  world.keepingOld { expect(world.move().run(), "moved") }
  world.checkMoved()
}

test("old preferences without a folder") { world in
  world.set(world.oldID, world.everyKind)
  world.keepingOld { expect(world.move().run(), "moved") }
  world.checkMoved()
  check(!files.fileExists(atPath: world.new), "no folder was made")
}

for (what, path) in [
  ("file", "background_apps/2026-12-01.json"), ("folder", "background_apps"),
] {
  test("a \(what) that cannot be read") { world in
    world.fill()
    let locked = "\(world.old)/\(path)"
    chmod(locked, 0)
    expect(
      world.move().run(), "cannot read \((path as NSString).lastPathComponent)")
    world.checkNothingMoved()
    // Try again, after it was put right.
    chmod(locked, 0o700)
    world.keepingOld { expect(world.move().run(), "moved") }
    world.checkMoved()
  }
}

test("old preferences that may not be read") { world in
  let file = "\(world.preferences)/\(world.oldID).plist"
  (["flutter.text": "a"] as NSDictionary).write(toFile: file, atomically: true)
  chmod(file, 0)
  expect(world.move().run(), "cannot read \(world.oldID).plist")
  check(world.mark == nil, "not taken for somebody new")
  chmod(file, 0o600)
  expect(world.move().run(), "moved")
  world.checkMoved()
}

test("old preferences that are damaged") { world in
  let file = "\(world.preferences)/\(world.oldID).plist"
  try Data("damaged {{{".utf8).write(to: URL(fileURLWithPath: file))
  expect(world.move().run(), "cannot read \(world.oldID).plist")
  world.checkNothingMoved()
  check(world.mark == nil, "not taken for somebody new")
  check(files.contents(atPath: file) == Data("damaged {{{".utf8), "as before")
}

test("links in the old folder") { world in
  world.fill()
  let outside = "\(world.home)/outside"
  world.write("\(outside)/days/2026-11-30.json", "outside")
  func link(_ name: String, _ target: String) {
    try! files.createSymbolicLink(
      atPath: "\(world.old)/\(name)", withDestinationPath: target)
  }
  link("days", "\(outside)/days")
  link("file.json", "\(outside)/days/2026-11-30.json")
  link("nowhere", "\(outside)/missing")
  world.keepingOld { expect(world.move().run(), "moved") }
  let copied = world.contents(world.new)
  let text = Data("outside".utf8).base64EncodedString()
  check(copied["days"] == "folder", "a folder of its own")
  check(copied["days/2026-11-30.json"] == text, "with what is in it")
  check(copied["file.json"] == text, "a file of its own")
  check(copied["nowhere"] == "-> \(outside)/missing", "still leads nowhere")
}

test("the old folder is itself a link") { world in
  world.fill()
  let elsewhere = "\(world.home)/elsewhere"
  try files.moveItem(atPath: world.old, toPath: elsewhere)
  try files.createSymbolicLink(atPath: world.old, withDestinationPath: elsewhere)
  expect(world.move().run(), "moved")
  check(world.contents(world.new) == world.contents(elsewhere), "every file")
  check(
    (try? files.destinationOfSymbolicLink(atPath: world.new)) == nil,
    "a folder of its own")
}

test("a link to the folder around it") { world in
  world.fill()
  try files.createSymbolicLink(
    atPath: "\(world.old)/background_apps/round", withDestinationPath: world.old)
  world.keepingOld { expect(world.move().run(), "cannot read round") }
  world.checkNothingMoved()
}

test("a pipe in the old folder") { world in
  world.fill()
  mkfifo("\(world.old)/pipe", 0o600)
  expect(world.move().run(), "moved")
  check(!files.fileExists(atPath: "\(world.new)/pipe"), "left out")
  check(files.fileExists(atPath: "\(world.new)/volume.json"), "the rest is there")
}

test("a large folder") { world in
  world.fill()
  for number in 0..<5000 {
    world.write("\(world.old)/many/\(number % 50)/\(number).json", "\(number)")
  }
  var large = Data(count: 100_000_000)
  large[99_999_999] = 7
  try large.write(to: URL(fileURLWithPath: "\(world.old)/large"))
  let start = Date()
  expect(world.move().run(), "moved")
  note(String(format: "5000 files and 100 MB in %.1f s", -start.timeIntervalSinceNow))
  world.checkMoved()
}

test("a full disk") { world in
  world.set(world.oldID, world.everyKind)
  let (image, disk) = ("\(world.home)/disk.dmg", world.support)
  check(
    run("/usr/bin/hdiutil", [
      "create", "-size", "20m", "-fs", "HFS+", "-volname", "check", image,
    ]) == 0, "a small disk")
  let attached = run("/usr/bin/hdiutil", [
    "attach", image, "-nobrowse", "-mountpoint", disk,
  ])
  check(attached == 0, "is there")
  if attached != 0 { return }
  defer { run("/usr/bin/hdiutil", ["detach", disk, "-force"]) }
  world.fillFolder()
  try Data(count: 6_000_000).write(to: URL(fileURLWithPath: "\(world.old)/large"))
  try Data(count: 11_000_000).write(to: URL(fileURLWithPath: "\(disk)/other"))
  world.keepingOld { expect(world.move().run(), "disk full") }
  world.checkNothingMoved()
  try files.removeItem(atPath: "\(disk)/other")
  world.keepingOld { expect(world.move().run(), "moved") }
  world.checkMoved()
}

test("the old app does not quit") { world in
  world.fill()
  var move = world.move()
  move.quitOldApp = { false }
  world.keepingOld { expect(move.run(), "stays") }
  world.checkNothingMoved()
  check(world.mark == nil, "nothing at all was written")
  world.keepingOld { expect(world.move().run(), "moved") }
  world.checkMoved()
}

test("what the old app stores while it quits comes along") { world in
  world.fill()
  var move = world.move()
  move.quitOldApp = {
    run("/usr/bin/defaults", ["write", world.oldID, "flutter.last", "session"])
    world.write("\(world.old)/background_apps/2026-12-02.json", "last")
    return true
  }
  expect(move.run(), "moved")
  check(world.newValues["flutter.last"] as? String == "session", "the value")
  world.checkMoved()
}

test("preferences that do not reach the disk") { world in
  world.fill()
  var move = DataMove(
    oldID: world.oldID, newID: world.newID, support: world.support,
    preferences: "\(world.home)/empty")
  move.patience = 0.3
  world.keepingOld { expect(move.run(), "not stored") }
  // The app may not go on with what is only in memory.
  world.checkNothingMoved()
  check(world.mark == nil, "not marked")
  world.keepingOld { expect(world.move().run(), "moved") }
  world.checkMoved()
}

test("only the mark does not reach the disk") { world in
  world.fillFolder()
  let empty = "\(world.home)/empty"
  world.write("\(empty)/x", "")
  NSDictionary().write(toFile: "\(empty)/\(world.newID).plist", atomically: true)
  var move = DataMove(
    oldID: world.oldID, newID: world.newID, support: world.support,
    preferences: empty)
  move.patience = 0.3
  world.keepingOld { expect(move.run(), "not stored") }
  world.checkNothingMoved()
}

test("old preferences in the file that macOS does not give") { world in
  let other = "\(world.home)/other"
  world.write("\(other)/x", "")
  (["flutter.text": "a"] as NSDictionary)
    .write(toFile: "\(other)/\(world.oldID).plist", atomically: true)
  var move = DataMove(
    oldID: world.oldID, newID: world.newID, support: world.support,
    preferences: other)
  move.patience = 0.3
  expect(move.run(), "cannot read \(world.oldID).plist")
  check(world.mark == nil, "not taken for somebody new")
}

test("a copy that is not equal") { world in
  world.fill()
  var move = world.move()
  let copy = "\(world.support)/\(world.newID).moving/copy/volume.json"
  move.after = { if $0 == .copied { world.write(copy, "{\"tên\": \"Dự xn\"}") } }
  world.keepingOld {
    expect(move.run(), "other: \(world.old)/volume.json changed")
  }
  world.checkNothingMoved()
  move.after = { if $0 == .copied { try files.removeItem(atPath: copy) } }
  world.keepingOld { expect(move.run(), "other: \(world.old) changed") }
  world.checkNothingMoved()
}

test("a value that is not equal") { world in
  world.fill()
  var move = world.move()
  move.after = {
    if $0 == .stored { world.set(world.newID, ["flutter.whole": 1]) }
  }
  // With a file already there, macOS writes later, and then the wrong value.
  world.set(world.newID, ["AppleSomething": "kept"])
  move.patience = 13
  world.keepingOld { expect(move.run(), "not stored") }
  check(world.mark == nil, "not marked")
  check(world.newValues.keys.sorted() == ["AppleSomething"], "taken back")
}

test("the old app stores something in the middle of it") { world in
  world.fill()
  var move = world.move()
  move.after = {
    if $0 == .stored { world.set(world.oldID, ["flutter.text": "later"]) }
  }
  expect(move.run(), "other: \(world.oldID) changed")
  check(world.mark == nil, "not marked")
  world.keepingOld { expect(world.move().run(), "moved") }
  world.checkMoved()
}

test("the dialogs in every language") { _ in
  let languages = DataMoveWords.byLanguage
  check(Set(languages.keys) == Set(MenuWords.byLanguage.keys), "all of the app")
  var texts: [String: String] = [:]
  for (language, words) in languages.sorted(by: { $0.key < $1.key }) {
    for (label, value) in Mirror(reflecting: words).children {
      let (label, text) = (label!, value as! String)
      // Nothing left in another language.
      check(texts[text] == nil, "\(language).\(label) is also \(texts[text] ?? "")")
      texts[text] = "\(language).\(label)"
      let wanted = [
        "movedMeaning": "{places}", "bothMeaning": "{places}",
        "failedMeaning": "{places}", "cannotRead": "{path}", "other": "{detail}",
      ][label]
      let found = text.range(of: #"\{\w+\}"#, options: .regularExpression)
        .map { String(text[$0]) }
      check(found == wanted, "\(language).\(label) has \(found ?? "no place")")
    }
  }
  check(MenuWords.language(stored: "\"ja\"") == "ja", "the chosen language")
  check(MenuWords.language(stored: nil) == "vi", "no choice: as Language in Dart")
  check(MenuWords.language(stored: "\"xx\"") == "vi", "a damaged choice as well")
  check(languages[MenuWords.language(stored: "\"mac\"")] != nil, "that of the Mac")
}

// MARK: Running them

// CHECK_ONLY=<part of a title> runs only those, for guards.py.
if let part = ProcessInfo.processInfo.environment["CHECK_ONLY"] {
  tests = tests.filter { $0.title.contains(part) }
  precondition(!tests.isEmpty, "no such case")
}

var reports: [Int: Report] = [:]
let queue = OperationQueue()
queue.maxConcurrentOperationCount = 4
for (index, test) in tests.enumerated() {
  queue.addOperation {
    let (report, world) = (Report(test.title), World())
    Thread.current.threadDictionary["report"] = report
    do { try test.body(world) } catch { check(false, "\(error)") }
    world.clean()
    lock.lock()
    reports[index] = report
    worlds.append(world)
    lock.unlock()
  }
}
queue.waitUntilAllOperationsAreFinished()
worlds.forEach { $0.cleanPreferences() }

var (problems, checked) = (0, 0)
for index in tests.indices {
  let report = reports[index]!
  print(report.lines.joined(separator: "\n"))
  problems += report.problems
  checked += report.checked
}
print(problems == 0 ? "\(checked) checks, all right" : "\(problems) of \(checked) WRONG")
exit(problems == 0 ? 0 : 1)
