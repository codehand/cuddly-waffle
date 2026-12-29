import Foundation

/// Brings the data of the version with the old bundle id to this one.
///
/// macOS keeps what an app stores under its bundle id: the preferences, and
/// the folder in Application Support that BackgroundAppsChannel names. After
/// 1.0.0 the id changed, so the next version looks in new places. This copies
/// both there at its first start, before Flutter runs: Dart takes an empty
/// store for a new installation and writes into it at once.
///
/// - What is there under the old id is only read, never changed or deleted.
/// - A folder "<new id>.moving" is there from the first thing that is written
///   to the last. It allows the next start to replace what a copy that broke
///   off left behind. Without it, whatever is there belongs to the app and is
///   not touched.
/// - All preferences are set in one call, with a mark among them that says
///   from which id they came and when. So the mark is there exactly when
///   everything is, and with it nothing is moved again.
/// - Two copies of the app can be opened at once. Only one moves at a time;
///   the other waits and then finds the mark. Otherwise the failure of one
///   would take back what the other has just finished.
/// - The app must not go on to Flutter while a move is unfinished. Records
///   it makes now would be replaced by the next start.
///
/// Free of AppKit and Flutter, and everything it reads or writes is a
/// parameter: test/data_move_test.dart runs it on made-up folders and
/// preferences. DataMoveAtStart has the dialogs.
struct DataMove {
  let oldID: String
  let newID: String
  /// Application Support. Each id has a folder in it.
  let support: String
  /// Where macOS writes the preferences. They are read and set through
  /// macOS; this is only for looking whether they are really on the disk.
  let preferences: String
  /// Asks the old app to quit, and says whether it is gone. It stores its
  /// open session then, so nothing is copied before.
  var quitOldApp: () -> Bool = { true }
  /// For the tests: called after each step.
  var after: (Step) throws -> Void = { _ in }
  /// How long macOS may take to write preferences to the disk. A new file
  /// is there at once, but a change to one took up to ten seconds.
  var patience: TimeInterval = 20
  /// How long to wait for another copy of the app that is moving. It may wait
  /// for the old app and for the disk itself, one after the other.
  var patienceForOther: TimeInterval = 90

  enum Step: String, CaseIterable {
    case begun, copied, compared, renamed, stored, done
  }

  enum Outcome {
    /// Moved before, or there is nothing to move.
    case nothingToDo
    case moved
    /// Nothing was written.
    case oldAppStays
    /// This version has records of its own, not from a move. Nothing was
    /// written. The caller says so and then calls `keepOwnRecords`.
    case ownRecords
    /// Everything is as it was before, and the next try starts again.
    case failed(Failure)
  }

  enum Failure: Error {
    case diskFull
    case cannotRead(String)
    /// The preferences do not reach the disk.
    case notStored
    /// Another copy of the app is moving, and does not come to an end.
    case busy
    case other(String)
  }

  /// Where the old data is, for the dialogs.
  var oldFolder: String { "\(support)/\(oldID)" }
  var oldPreferences: String { "\(preferences)/\(oldID).plist" }

  private var newFolder: String { "\(support)/\(newID)" }
  private var newPreferences: String { "\(preferences)/\(newID).plist" }
  private var unfinished: String { "\(support)/\(newID).moving" }
  private var copy: String { "\(unfinished)/copy" }

  // Not "flutter.": Dart sees only names that begin so. Deleting everything
  // recorded leaves the mark alone, so the old data does not come back.
  static let markKey = "brainrot_data_move"
  enum Mark: String { case moved, nothing, kept }

  func run() -> Outcome {
    do {
      // Before the mark is read: a move under way can still take it back.
      let turn = try waitForTurn()
      defer { if let turn { close(turn) } }

      if values(of: newID)[Self.markKey] != nil {
        // Of a move that ended after its last step but one.
        try? FileManager.default.removeItem(atPath: unfinished)
        return .nothingToDo
      }
      let hasFolder = try hasContent(oldFolder)
      if !hasFolder, try readOldPreferences().isEmpty {
        // As for everybody who never had the old version. Should the mark
        // not get to the disk, the next start looks again.
        set([:], .nothing)
        return .nothingToDo
      }
      let brokeOff = try Self.kind(unfinished) != nil
      if !brokeOff, try hasOwnRecords() { return .ownRecords }
      if !quitOldApp() { return .oldAppStays }

      do {
        try move()
        return .moved
      } catch {
        undo()
        throw error
      }
    } catch let failure as Failure {
      return .failed(failure)
    } catch {
      return .failed(.other(error.localizedDescription))
    }
  }

  /// A text of the old preferences, also when the move fails; `unknown` when
  /// they are there but cannot be read.
  func oldValue(of key: String, unknown: String) -> String? {
    guard isOldReadable else { return unknown }
    return Self.dictionary(at: oldPreferences)?[key] as? String
  }

  /// This version goes on with its own records, and does not ask again.
  func keepOwnRecords() { set([:], .kept) }

  /// Locks Application Support itself, so no file stays behind. The lock goes
  /// when the result is closed or the process ends, however it ends.
  ///
  /// Asks again and again instead of waiting in the call, which could last
  /// for good. Without a lock, because the folder is not there or its disk
  /// knows none, it goes on alone: somebody new must not be kept out, and a
  /// move without that folder fails by itself.
  private func waitForTurn() throws -> Int32? {
    var folder: Int32
    repeat {
      folder = open(support, O_RDONLY | O_CLOEXEC)
    } while folder < 0 && errno == EINTR
    guard folder >= 0 else { return nil }
    let start = Date()
    while flock(folder, LOCK_EX | LOCK_NB) != 0 {
      guard errno == EWOULDBLOCK || errno == EINTR else { break }
      if -start.timeIntervalSinceNow > patienceForOther {
        close(folder)
        throw Failure.busy
      }
      usleep(20_000)
    }
    return folder
  }

  private func move() throws {
    let files = FileManager.default
    if try Self.kind(unfinished) == nil {
      guard mkdir(unfinished, 0o700) == 0 else { throw Self.writing(errno) }
    }
    try after(.begun)

    if try Self.kind(oldFolder) != nil {
      if try Self.kind(copy) != nil { try files.removeItem(atPath: copy) }
      try copyFolder(oldFolder, to: copy, inside: [])
      try after(.copied)
      try compare(oldFolder, copy)
      try after(.compared)
      // From a move that broke off, or empty; see hasOwnRecords.
      if try Self.kind(newFolder) != nil {
        try files.removeItem(atPath: newFolder)
      }
      guard rename(copy, newFolder) == 0 else { throw Self.writing(errno) }
      try after(.renamed)
    }

    let old = try readOldPreferences()
    set(old, .moved)
    try after(.stored)
    try waitForDisk(old)
    // Had the old app been opened again meanwhile, this would be a copy of
    // neither before nor after.
    guard Self.equal(try readOldPreferences(), old) else {
      throw Failure.other("\(oldID) changed")
    }
    try files.removeItem(atPath: unfinished)
    try after(.done)
  }

  /// After a failure nothing of the copy stays, so that whatever is there at
  /// the next start is the app's own. If this breaks off as well, `unfinished`
  /// is still there and says that it is not.
  private func undo() {
    let files = FileManager.default
    do {
      set([:], nil)
      if try Self.kind(newFolder) != nil {
        try files.removeItem(atPath: newFolder)
      }
      try files.removeItem(atPath: unfinished)
    } catch {
      // On a full disk at least this has to go.
      try? files.removeItem(atPath: copy)
    }
  }

  // MARK: Preferences

  private func values(of id: String) -> [String: Any] {
    CFPreferencesCopyMultiple(
      nil, id as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost
    ) as? [String: Any] ?? [:]
  }

  /// Looks at the file first. For one that it cannot read, macOS answers
  /// with nothing at all, which must not pass for "never used", and it takes
  /// a damaged one away.
  private func readOldPreferences() throws -> [String: Any] {
    let start = Date()
    while true {
      var isInFile = false
      if try Self.kind(oldPreferences) != nil {
        guard let file = Self.dictionary(at: oldPreferences) else {
          throw Failure.cannotRead(oldPreferences)
        }
        isInFile = !file.isEmpty
      }
      let values = values(of: oldID)
      // Otherwise they were deleted a moment ago, and the file is behind.
      if !values.isEmpty || !isInFile { return values }
      if -start.timeIntervalSinceNow > patience {
        throw Failure.cannotRead(oldPreferences)
      }
      usleep(20_000)
    }
  }

  /// Also when there is no file.
  private var isOldReadable: Bool {
    if Self.dictionary(at: oldPreferences) != nil { return true }
    return (try? Self.kind(oldPreferences) == nil) ?? false
  }

  private static func dictionary(at path: String) -> [String: Any]? {
    guard let data = FileManager.default.contents(atPath: path) else { return nil }
    return try? PropertyListSerialization.propertyList(from: data, format: nil)
      as? [String: Any]
  }

  private static func equal(_ one: [String: Any], _ other: [String: Any]) -> Bool {
    NSDictionary(dictionary: one).isEqual(to: other)
  }

  /// Sets `values` and the mark in one call. A move replaces what the app has
  /// there, and no mark takes it all away again; what macOS itself stored for
  /// the new id stays.
  private func set(_ values: [String: Any], _ mark: Mark?) {
    var new = values
    if let mark {
      new[Self.markKey] = ["state": mark.rawValue, "from": oldID, "at": Date()]
    }
    var left: [String] = []
    if mark == .moved || mark == nil {
      // Not when the old ones cannot be read; see readOldPreferences.
      let moved = isOldReadable ? self.values(of: oldID) : [:]
      left = self.values(of: newID).keys.filter {
        new[$0] == nil
          && ($0.hasPrefix("flutter.") || $0 == Self.markKey || moved[$0] != nil)
      }
    }
    CFPreferencesSetMultiple(
      new as CFDictionary, left as CFArray, newID as CFString,
      kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    CFPreferencesSynchronize(
      newID as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
  }

  /// Until `values` and the mark are in the file. Setting them says nothing
  /// about a full disk: macOS keeps them in memory and writes later.
  private func waitForDisk(_ values: [String: Any]) throws {
    let start = Date()
    while true {
      if let file = Self.dictionary(at: newPreferences), file[Self.markKey] != nil,
        Self.equal(file.filter { values[$0.key] != nil }, values)
      { return }
      if -start.timeIntervalSinceNow > patience { throw Failure.notStored }
      usleep(20_000)
    }
  }

  private func hasOwnRecords() throws -> Bool {
    if values(of: newID).keys.contains(where: { $0.hasPrefix("flutter.") }) {
      return true
    }
    return try hasContent(newFolder)
  }

  // MARK: Files

  private enum Kind: Equatable {
    case file
    case folder(device: dev_t, number: ino_t)
    /// A link that leads nowhere.
    case link(String)
    /// A pipe or a socket: nothing is stored in it.
    case other
  }

  /// What is at `path`, or behind it when it is a link; nil when nothing is.
  ///
  /// Links are followed because the old app followed them. Copied as a link,
  /// a folder would be shared by both versions, and the new one would write
  /// into the data of the old one.
  private static func kind(_ path: String) throws -> Kind? {
    var info = stat()
    if stat(path, &info) == 0 {
      switch info.st_mode & S_IFMT {
      case S_IFREG: return .file
      case S_IFDIR: return .folder(device: info.st_dev, number: info.st_ino)
      default: return .other
      }
    }
    guard errno == ENOENT || errno == ELOOP else { throw reading(path) }
    if lstat(path, &info) != 0 {
      if errno == ENOENT { return nil }
      throw reading(path)
    }
    guard
      let target = try? FileManager.default.destinationOfSymbolicLink(
        atPath: path)
    else { throw reading(path) }
    return .link(target)
  }

  private static func names(in folder: String) throws -> [String] {
    do {
      return try FileManager.default.contentsOfDirectory(atPath: folder).sorted()
    } catch {
      throw Failure.cannotRead(folder)
    }
  }

  private func hasContent(_ folder: String) throws -> Bool {
    guard case .folder = try Self.kind(folder) else {
      return try Self.kind(folder) != nil
    }
    // The Finder leaves one in every folder it shows.
    return try Self.names(in: folder).contains { $0 != ".DS_Store" }
  }

  private func copyFolder(_ from: String, to: String, inside: [Kind]) throws {
    guard let folder = try Self.kind(from), case .folder = folder else {
      throw Failure.cannotRead(from)
    }
    // A link to a folder around it has no end.
    if inside.contains(folder) { throw Failure.cannotRead(from) }
    let names = try Self.names(in: from)
    guard mkdir(to, 0o700) == 0 else { throw Self.writing(errno) }
    for name in names {
      let (old, new) = ("\(from)/\(name)", "\(to)/\(name)")
      switch try Self.kind(old) {
      case .folder: try copyFolder(old, to: new, inside: inside + [folder])
      case .file: try copyFile(old, to: new)
      case .link(let target):
        guard symlink(target, new) == 0 else { throw Self.writing(errno) }
      case .other: break
      case nil: throw Failure.cannotRead(old)
      }
    }
  }

  private func copyFile(_ from: String, to: String) throws {
    let source = open(from, O_RDONLY)
    guard source >= 0 else { throw Self.reading(from) }
    defer { close(source) }
    let target = open(to, O_WRONLY | O_CREAT | O_EXCL, 0o600)
    guard target >= 0 else { throw Self.writing(errno) }
    defer { close(target) }
    // fsync: the mark must not be on the disk before the files are.
    guard fcopyfile(source, target, nil, copyfile_flags_t(COPYFILE_DATA)) == 0,
      fsync(target) == 0
    else {
      throw errno == ENOSPC || errno == EDQUOT
        ? Failure.diskFull : Failure.cannotRead(from)
    }
  }

  private func compare(_ from: String, _ to: String) throws {
    let names = try Self.names(in: from).filter {
      try Self.kind("\(from)/\($0)") != .other
    }
    guard try Self.names(in: to) == names else {
      throw Failure.other("\(from) changed")
    }
    for name in names {
      let (old, new) = ("\(from)/\(name)", "\(to)/\(name)")
      let same: Bool
      switch (try Self.kind(old), try Self.kind(new)) {
      case (.folder, .folder):
        try compare(old, new)
        same = true
      case (.file, .file):
        // Asked about a link, it compares the link.
        same = FileManager.default.contentsEqual(
          atPath: URL(fileURLWithPath: old).resolvingSymlinksInPath().path,
          andPath: new)
      case (.link(let one), .link(let other)): same = one == other
      default: same = false
      }
      if !same { throw Failure.other("\(old) changed") }
    }
  }

  private static func reading(_ path: String) -> Failure { .cannotRead(path) }

  private static func writing(_ code: Int32) -> Failure {
    code == ENOSPC || code == EDQUOT
      ? .diskFull : .other(String(cString: strerror(code)))
  }
}
