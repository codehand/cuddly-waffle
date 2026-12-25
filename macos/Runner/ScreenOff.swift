import Foundation

/// Turns the screen off, and only the screen: what `pmset displaysleepnow`
/// does in a Terminal. The Mac keeps running, unless macOS puts it to sleep
/// afterwards: on battery, with the lid closed, or, also on power, when it
/// is set to sleep after a time. macOS holds that sleep back only while the
/// screen is on.
///
/// The five seconds before it, and everything else about the button of the
/// panel, are in Dart (lib/services/screen_off_service.dart), which asks for
/// this over the menu bar channel when they are over. What stays here is what
/// has to be decided at the last moment, on the thread where clicks and the
/// end of the app arrive: whether the screen may still go off. A click that
/// cancels and Dart's own clock can cross on their way, and so can quitting;
/// then this side has the last word, and the screen stays on.
///
/// Free of Flutter, so that test/screen_off_command_test.dart can compile it
/// alone and run it with another program in the place of pmset.
enum ScreenOff {
  /// A program and what it is started with. It is started directly, never
  /// through a shell: nobody interprets a word of it.
  struct Command {
    var path: String
    var arguments: [String]
  }

  static let pmset = Command(
    path: "/usr/bin/pmset", arguments: ["displaysleepnow"])

  /// How long the program may take. pmset answers at once.
  static let limit: TimeInterval = 5

  /// For a trial of the app that must leave the screen on: started with
  /// BRAINROT_SCREEN_OFF=skip nothing is run and it counts as done, with
  /// BRAINROT_SCREEN_OFF=fail nothing is run and it counts as failed.
  static let trialVariable = "BRAINROT_SCREEN_OFF"

  enum Outcome: Equatable {
    /// macOS took the command.
    case done
    /// Nothing was asked of macOS, for the reason given: "cancelled" or
    /// "quitting". The screen stays on.
    case held(String)
    /// The program did not start, ended with an error, or did not end.
    case failed(String)

    /// As it crosses the channel; see ScreenOffService.fromNative in Dart.
    var message: [String: String] {
      switch self {
      case .done: return ["outcome": "done"]
      case .held(let reason): return ["outcome": "held", "detail": reason]
      case .failed(let reason): return ["outcome": "failed", "detail": reason]
      }
    }
  }

  private static let lock = NSLock()
  private static var isQuitting = false
  private static var cancelled: Int?

  /// The app is about to end: from now on the screen stays on, whatever is
  /// asked. Whoever lets the app end calls this first.
  static func stayOnForQuitting() {
    lock.lock()
    isQuitting = true
    lock.unlock()
  }

  /// The countdown with this number was cancelled by a click. Dart hears of
  /// it a moment later; should its clock run out before that, the screen
  /// stays on all the same.
  static func cancel(_ countdown: Int) {
    lock.lock()
    cancelled = countdown
    lock.unlock()
  }

  /// Why the screen stays on although [countdown] has run out, or nil.
  static func reasonToStayOn(_ countdown: Int) -> String? {
    lock.lock()
    defer { lock.unlock() }
    if isQuitting { return "quitting" }
    if cancelled == countdown { return "cancelled" }
    return nil
  }

  /// Turns the screen off when [countdown] has run out, and says what became
  /// of it, on the main queue.
  ///
  /// The program runs on another queue: the main thread never waits for it,
  /// so quitting is not held up by it either.
  static func turnOff(
    countdown: Int,
    command: Command = pmset,
    limit: TimeInterval = limit,
    environment: [String: String] = ProcessInfo.processInfo.environment,
    completion: @escaping (Outcome) -> Void
  ) {
    if let reason = reasonToStayOn(countdown) {
      return completion(.held(reason))
    }
    switch environment[trialVariable] {
    case "skip": return completion(.done)
    case "fail": return completion(.failed("\(trialVariable)=fail"))
    default: break
    }
    DispatchQueue.global(qos: .userInitiated).async {
      // Asked again: the click or the end may have come in the meantime.
      let outcome =
        reasonToStayOn(countdown).map { Outcome.held($0) }
        ?? run(command, limit: limit)
      DispatchQueue.main.async { completion(outcome) }
    }
  }

  /// Starts [command] and waits for its end, [limit] seconds at most.
  static func run(_ command: Command, limit: TimeInterval) -> Outcome {
    let name = (command.path as NSString).lastPathComponent
    let process = Process()
    process.executableURL = URL(fileURLWithPath: command.path)
    process.arguments = command.arguments
    process.standardInput = FileHandle.nullDevice
    process.standardOutput = FileHandle.nullDevice
    let errors = Pipe()
    process.standardError = errors
    let ended = DispatchSemaphore(value: 0)
    process.terminationHandler = { _ in ended.signal() }
    do {
      try process.run()
    } catch {
      return .failed("\(name) did not start: \(error.localizedDescription)")
    }
    if ended.wait(timeout: .now() + limit) == .timedOut {
      kill(process.processIdentifier, SIGKILL)
      return .failed("\(name) did not end within \(limit) seconds")
    }
    if process.terminationReason == .exit, process.terminationStatus == 0 {
      return .done
    }
    let how =
      process.terminationReason == .exit
      ? "ended with \(process.terminationStatus)"
      : "was stopped by signal \(process.terminationStatus)"
    let said = whatIsWaiting(in: errors.fileHandleForReading)
    return .failed(said.isEmpty ? "\(name) \(how)" : "\(name) \(how): \(said)")
  }

  /// What the ended program wrote, as far as it is there already. Never
  /// waits: something the program started may still hold the other end.
  private static func whatIsWaiting(in handle: FileHandle) -> String {
    let descriptor = handle.fileDescriptor
    _ = fcntl(descriptor, F_SETFL, fcntl(descriptor, F_GETFL) | O_NONBLOCK)
    var buffer = [UInt8](repeating: 0, count: 2048)
    let count = read(descriptor, &buffer, buffer.count)
    guard count > 0 else { return "" }
    return String(decoding: buffer[0..<count], as: UTF8.self)
      .trimmingCharacters(in: .whitespacesAndNewlines)
  }
}
