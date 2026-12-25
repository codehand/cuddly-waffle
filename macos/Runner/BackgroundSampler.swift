import Foundation
import Security

/// One reading of every process on the Mac: who runs, since when, and what it
/// costs. This is how the app sees work that happens off screen: helpers,
/// virtual machines and system extensions, which NSWorkspace never lists.
///
/// It never reads command line arguments, the environment or open files; they
/// carry passwords and tokens. Executable path and bundle names only.
///
/// Free of Flutter on purpose, so that a plain swiftc harness can run the
/// same code; BackgroundAppsChannel below feeds the readings to Dart, which
/// does all grouping and counting (lib/ui/background_model.dart).
enum BackgroundSampler {

  /// CPU times from proc_pid_rusage come in mach time units.
  private static let machToSeconds: Double = {
    var info = mach_timebase_info_data_t()
    mach_timebase_info(&info)
    return Double(info.numer) / Double(info.denom) / 1_000_000_000
  }()

  /// What a bundle says about itself. Reading it opens files, and for the
  /// team even the code signature, so it is kept per bundle path. Only the
  /// sampler's own queue touches the cache.
  private struct BundleFacts {
    var id: String?
    var name: String
    /// nil: not read yet. .some(nil): read, the bundle names no team.
    var teamId: String??
  }
  private static var bundleCache: [String: BundleFacts] = [:]

  /// Every process, as channel-safe values: pid, start, path, root, and when
  /// readable cpu (seconds), mem (bytes) and memApprox; for a process inside
  /// a bundle also bundle, bundleId, bundleName, and teamId where an unmatched
  /// system extension makes it worth reading.
  static func sample() -> [[String: Any]] {
    var entries: [[String: Any]] = []
    // pid -> entry index of the processes proc_pid_rusage refused: those of
    // root and other users. ps still knows their CPU time and resident size.
    var refused: [pid_t: Int] = [:]

    for process in allProcesses() {
      var pathBuffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
      // Gone between the listing and now, or the kernel's own.
      guard proc_pidpath(process.pid, &pathBuffer, UInt32(pathBuffer.count)) > 0
      else { continue }
      let path = String(cString: pathBuffer)

      var entry: [String: Any] = [
        "pid": Int(process.pid),
        "start": process.start,
        "path": path,
        "root": process.uid == 0,
      ]

      var usage = rusage_info_current()
      let read = withUnsafeMutablePointer(to: &usage) { pointer in
        pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
          proc_pid_rusage(process.pid, RUSAGE_INFO_CURRENT, $0)
        }
      }
      if read == 0 {
        entry["cpu"] =
          (Double(usage.ri_user_time) + Double(usage.ri_system_time))
          * machToSeconds
        entry["mem"] = Int(usage.ri_phys_footprint)
        entry["memApprox"] = false
      } else {
        refused[process.pid] = entries.count
      }

      if let bundlePath = outermostBundle(of: path) {
        let facts = facts(for: bundlePath)
        entry["bundle"] = bundlePath
        entry["bundleName"] = facts.name
        if let id = facts.id { entry["bundleId"] = id }
      }
      entries.append(entry)
    }

    if !refused.isEmpty { fillFromPs(refused, into: &entries) }
    addTeamIds(to: &entries)
    return entries
  }

  /// pid, uid and start time of every process, from one sysctl. Unlike
  /// proc_pidinfo, it answers for the processes of root and other users too.
  private static func allProcesses()
    -> [(pid: pid_t, uid: uid_t, start: Double)]
  {
    var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0]
    var size = 0
    guard sysctl(&mib, 4, nil, &size, nil, 0) == 0 else { return [] }
    // Room for what starts while this runs; the kernel returns what fits.
    size += 64 * MemoryLayout<kinfo_proc>.stride
    var buffer = [UInt8](repeating: 0, count: size)
    guard
      buffer.withUnsafeMutableBytes({
        sysctl(&mib, 4, $0.baseAddress, &size, nil, 0)
      }) == 0
    else { return [] }

    let count = size / MemoryLayout<kinfo_proc>.stride
    return buffer.withUnsafeBytes { raw in
      let processes = raw.bindMemory(to: kinfo_proc.self)
      return (0..<count).compactMap { index in
        let process = processes[index]
        let pid = process.kp_proc.p_pid
        guard pid > 0 else { return nil }
        let started = process.kp_proc.p_un.__p_starttime
        return (
          pid: pid,
          uid: process.kp_eproc.e_ucred.cr_uid,
          start: Double(started.tv_sec) + Double(started.tv_usec) / 1_000_000
        )
      }
    }
  }

  /// One ps run fills cpu and mem of every process whose rusage was refused.
  /// Its resident size is a rougher measure than the footprint, so these are
  /// marked memApprox.
  private static func fillFromPs(
    _ refused: [pid_t: Int], into entries: inout [[String: Any]]
  ) {
    let ps = Process()
    ps.executableURL = URL(fileURLWithPath: "/bin/ps")
    ps.arguments = ["-axo", "pid=,time=,rss="]
    let out = Pipe()
    ps.standardOutput = out
    ps.standardError = Pipe()
    do { try ps.run() } catch { return }
    // Read before waiting, or a full pipe would deadlock both.
    let data = out.fileHandleForReading.readDataToEndOfFile()
    ps.waitUntilExit()
    guard let text = String(data: data, encoding: .utf8) else { return }

    for line in text.split(separator: "\n") {
      let fields = line.split(separator: " ", omittingEmptySubsequences: true)
      guard fields.count >= 3,
        let pid = pid_t(fields[0]),
        let index = refused[pid],
        let cpu = cpuSeconds(fromPsTime: String(fields[1])),
        let residentKilobytes = Int(fields[2])
      else { continue }
      entries[index]["cpu"] = cpu
      entries[index]["mem"] = residentKilobytes * 1024
      entries[index]["memApprox"] = true
    }
  }

  /// ps prints CPU time as "154:43.08" (minutes:seconds), with an hours part
  /// on some systems.
  static func cpuSeconds(fromPsTime time: String) -> Double? {
    var parts = time.split(separator: ":").map(String.init)
    guard (1...3).contains(parts.count),
      let seconds = Double(parts.removeLast())
    else { return nil }
    var total = seconds
    var scale = 60.0
    while let part = parts.popLast() {
      guard let value = Double(part) else { return nil }
      total += value * scale
      scale *= 60
    }
    return total
  }

  /// The bundle a path belongs to, outermost first: a helper inside an app,
  /// however deep, belongs to the app. Nil for plain executables.
  static func outermostBundle(of path: String) -> String? {
    let components = path.split(separator: "/", omittingEmptySubsequences: false)
    for (index, component) in components.enumerated()
    where index < components.count - 1 {
      if component.hasSuffix(".app") || component.hasSuffix(".systemextension")
        || component.hasSuffix(".appex")
      {
        return components[0...index].joined(separator: "/")
      }
    }
    return nil
  }

  private static func facts(for bundlePath: String) -> BundleFacts {
    if let cached = bundleCache[bundlePath] { return cached }
    let info = Bundle(path: bundlePath)?.infoDictionary
    let facts = BundleFacts(
      id: info?["CFBundleIdentifier"] as? String,
      name: (info?["CFBundleDisplayName"] as? String)
        ?? (info?["CFBundleName"] as? String)
        ?? URL(fileURLWithPath: bundlePath)
        .deletingPathExtension().lastPathComponent,
      teamId: nil)
    bundleCache[bundlePath] = facts
    return facts
  }

  /// A system extension runs far from the app it belongs to, under
  /// /Library/SystemExtensions. When its bundle id alone cannot say whose it
  /// is, the team that signed it can; Dart decides, this only adds teamId to
  /// every bundled entry of such a sample. Teams are read once per bundle.
  private static func addTeamIds(to entries: inout [[String: Any]]) {
    // All apps first: an extension early in the list must still see every one.
    var appIds: [String] = []
    for entry in entries {
      guard let bundle = entry["bundle"] as? String,
        !bundle.hasSuffix(".systemextension"),
        let id = entry["bundleId"] as? String
      else { continue }
      appIds.append(id)
    }
    var hasUnmatched = false
    for entry in entries where isForeignExtension(entry) {
      let id = entry["bundleId"] as? String
      if id == nil || !appIds.contains(where: { isExtension(id!, of: $0) }) {
        hasUnmatched = true
        break
      }
    }
    for index in entries.indices {
      guard let bundle = entries[index]["bundle"] as? String,
        hasUnmatched || isForeignExtension(entries[index])
      else { continue }
      if let team = teamId(for: bundle) { entries[index]["teamId"] = team }
    }
  }

  /// A system extension that is not macOS's own. Apple's run without their
  /// app as a matter of course and are left out by Dart, so they must not
  /// make the sampler read every bundle's team.
  private static func isForeignExtension(_ entry: [String: Any]) -> Bool {
    guard let bundle = entry["bundle"] as? String,
      bundle.hasSuffix(".systemextension")
    else { return false }
    if let id = entry["bundleId"] as? String,
      id == "com.apple" || id.hasPrefix("com.apple.")
    {
      return false
    }
    return !bundle.hasPrefix("/System/") && !bundle.hasPrefix("/usr/")
  }

  /// Whether [extensionId] names an extension of the app with [appId]:
  /// io.tailscale.ipn.macsys.network-extension belongs to
  /// io.tailscale.ipn.macsys. Keep in step with the same rule in
  /// lib/ui/background_model.dart.
  static func isExtension(_ extensionId: String, of appId: String) -> Bool {
    extensionId == appId || extensionId.hasPrefix(appId + ".")
  }

  /// The team that signed the bundle, from the signature's information
  /// alone; nothing is verified, an identity is enough for grouping.
  static func teamId(for bundlePath: String) -> String? {
    if let known = bundleCache[bundlePath]?.teamId { return known }
    var team: String? = nil
    var code: SecStaticCode?
    if SecStaticCodeCreateWithPath(
      URL(fileURLWithPath: bundlePath) as CFURL, [], &code) == errSecSuccess,
      let code
    {
      var informationRef: CFDictionary?
      if SecCodeCopySigningInformation(
        code, SecCSFlags(rawValue: kSecCSSigningInformation), &informationRef)
        == errSecSuccess,
        let information = informationRef as? [String: Any]
      {
        team = information[kSecCodeInfoTeamIdentifier as String] as? String
      }
    }
    if bundleCache[bundlePath] == nil { _ = facts(for: bundlePath) }
    bundleCache[bundlePath]?.teamId = .some(team)
    return team
  }
}

#if canImport(FlutterMacOS)
  import AppKit
  import FlutterMacOS

  /// Serves "brainrot/background_apps": `sample` returns every process, and
  /// `storageDirectory` says where the feature may keep its files. A sample
  /// costs a few hundredths of a second, so it runs on its own queue; only
  /// the answer crosses back on the platform thread.
  ///
  /// `chooseFolder` is for the Volume tab of the same place: it opens the
  /// folder chooser of macOS and answers with the path that was chosen, or
  /// with nothing; see FolderChooser.
  ///
  /// `temperature` says how hot the Mac is: `level` is what macOS itself
  /// says (ProcessInfo.thermalState, 0 to 3), `sensors` every temperature
  /// sensor that answered; see TemperatureSensors. The sensors have a queue
  /// of their own, so that a reading that takes long, or never comes back,
  /// holds up neither the sample of the processes nor the main thread.
  final class BackgroundAppsChannel: NSObject {
    private let channel: FlutterMethodChannel
    private let queue = DispatchQueue(
      label: "brainrot.background-apps", qos: .utility)
    private let sensorQueue = DispatchQueue(
      label: "brainrot.temperature-sensors", qos: .utility)

    /// Whether a reading of the sensors is out. Only the main thread, where
    /// calls arrive and answers leave, touches it.
    private var isReadingSensors = false

    init(messenger: FlutterBinaryMessenger) {
      channel = FlutterMethodChannel(
        name: "brainrot/background_apps", binaryMessenger: messenger)
      super.init()
      channel.setMethodCallHandler { [weak self] call, result in
        switch call.method {
        case "sample":
          self?.queue.async {
            let processes = BackgroundSampler.sample()
            DispatchQueue.main.async { result(["processes": processes]) }
          }
        case "temperature":
          self?.readTemperature(result)
        case "storageDirectory":
          result(BackgroundAppsChannel.storageDirectory())
        case "chooseFolder":
          let words = call.arguments as? [String: Any]
          FolderChooser.choose(
            message: words?["message"] as? String,
            button: words?["button"] as? String,
            in: NSApp.mainWindow ?? NSApp.keyWindow
          ) { path in result(path) }
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }

    private func readTemperature(_ result: @escaping FlutterResult) {
      // Public, and it costs nothing, so it never waits for the sensors.
      let level = ProcessInfo.processInfo.thermalState.rawValue
      // The reading before this one is still out: it took longer than the
      // minute between two samples, or hangs. No second one behind it.
      guard !isReadingSensors else {
        result(["level": level])
        return
      }
      isReadingSensors = true
      sensorQueue.async {
        let sensors = TemperatureSensors.read()
        DispatchQueue.main.async { [weak self] in
          self?.isReadingSensors = false
          result(["level": level, "sensors": sensors])
        }
      }
    }

    /// Application Support of this bundle id, so a build under another id
    /// (as for testing) never touches the real data.
    private static func storageDirectory() -> String? {
      guard
        let base = FileManager.default.urls(
          for: .applicationSupportDirectory, in: .userDomainMask
        ).first,
        let id = Bundle.main.bundleIdentifier
      else { return nil }
      return base.appendingPathComponent(id, isDirectory: true).path
    }
  }
#endif
