import AppKit

/// Stands in for brainrot in check.sh: it stores records where the app does,
/// and one more when it quits.
///
/// Opened, it runs until it is asked to quit. With arguments it only does
/// one thing and ends:
///   set <key> <value>, get <key>
let defaults = UserDefaults.standard
let given = CommandLine.arguments
let info = Bundle.main.infoDictionary!

func store(_ key: String, _ value: String) {
  defaults.set(value, forKey: key)
  defaults.synchronize()
}

if given.count > 2 {
  if given[1] == "set" { store(given[2], given[3]) }
  if given[1] == "get" { print(defaults.string(forKey: given[2]) ?? "nothing") }
  // At once, as after a quit: macOS writes the file later.
  fflush(stdout)
  _exit(0)
}

final class Delegate: NSObject, NSApplicationDelegate {
  func applicationDidFinishLaunching(_ notification: Notification) {
    let mark = "brainrot_data_move"
    // As DataMove.swift does it, in short.
    if let old = info["OldID"] as? String, defaults.string(forKey: mark) == nil,
      defaults.string(forKey: "flutter.app_usage_data") == nil
    {
      let values =
        CFPreferencesCopyMultiple(
          nil, old as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        as? [String: Any] ?? [:]
      values.forEach { defaults.set($1, forKey: $0) }
      defaults.set("moved", forKey: mark)
    }
    // A version that is broken.
    if info["Loses"] != nil { defaults.set("[]", forKey: "flutter.app_usage_data") }
    defaults.synchronize()
  }

  func applicationWillTerminate(_ notification: Notification) {
    store("flutter.at_quit", "stored")
    _exit(0)
  }
}

let delegate = Delegate()
NSApplication.shared.delegate = delegate
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.run()
