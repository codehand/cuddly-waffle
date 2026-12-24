import AppKit

/// Checks the real sampler outside the app: runs InputActivitySampler for a
/// while, takes its samples every five seconds as the Dart side does, adds up
/// the deltas the same way (a lower total only moves the baseline), and
/// compares the sums with one direct before-and-after reading of the same
/// counters. It also prints its own CPU use over the run.
///
///   ./check.sh [seconds]     default 60
///
/// A bare binary without a bundle identifier: it cannot touch the preferences
/// of com.example.brainrot, asks no process anything, and writes nothing.

let countedTypes: [(key: String, type: CGEventType)] = [
  ("k", .keyDown),
  ("l", .leftMouseDown),
  ("r", .rightMouseDown),
  ("o", .otherMouseDown),
  ("m", .mouseMoved),
  ("dl", .leftMouseDragged),
  ("dr", .rightMouseDragged),
  ("s", .scrollWheel),
]

func readCountersDirectly() -> [String: Int] {
  var totals: [String: Int] = [:]
  for (key, type) in countedTypes {
    totals[key] = Int(
      CGEventSource.counterForEventType(.hidSystemState, eventType: type))
  }
  return totals
}

let seconds =
  CommandLine.arguments.count > 1 ? Int(CommandLine.arguments[1]) ?? 60 : 60

let sampler = InputActivitySampler()
let before = readCountersDirectly()
let startedAt = Date()
sampler.start()

var accumulated: [String: Int] = [:]
var previous: [String: Int]?
var sampleCount = 0

func takeLikeDart() {
  for sample in sampler.takeSamples() {
    sampleCount += 1
    var totals: [String: Int] = [:]
    for (key, _) in countedTypes { totals[key] = sample[key] as? Int ?? 0 }
    if let last = previous {
      for (key, value) in totals {
        let baseline = last[key] ?? value
        accumulated[key, default: 0] += value >= baseline ? value - baseline : 0
      }
    }
    previous = totals
  }
}

let takeTimer = Timer(timeInterval: 5.0, repeats: true) { _ in takeLikeDart() }
RunLoop.main.add(takeTimer, forMode: .common)

DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(seconds)) {
  takeLikeDart()
  sampler.stop()
  let after = readCountersDirectly()
  let wall = Date().timeIntervalSince(startedAt)

  var usage = rusage()
  getrusage(RUSAGE_SELF, &usage)
  let cpu =
    Double(usage.ru_utime.tv_sec) + Double(usage.ru_utime.tv_usec) / 1e6
    + Double(usage.ru_stime.tv_sec) + Double(usage.ru_stime.tv_usec) / 1e6

  print("ran \(String(format: "%.1f", wall))s, \(sampleCount) samples")
  print("type  sampler  direct")
  var samplerSum = 0
  var directSum = 0
  for (key, _) in countedTypes {
    let direct = (after[key] ?? 0) - (before[key] ?? 0)
    let sampled = accumulated[key] ?? 0
    samplerSum += sampled
    directSum += direct
    print("\(key.padding(toLength: 5, withPad: " ", startingAt: 0)) "
      + "\(String(sampled).padding(toLength: 8, withPad: " ", startingAt: 0)) "
      + "\(direct)")
  }
  print("total \(samplerSum) vs \(directSum) "
    + "(may differ by events between the first direct read and the first sample)")
  print("cpu \(String(format: "%.3f", cpu))s over "
    + "\(String(format: "%.1f", wall))s wall = "
    + "\(String(format: "%.3f", cpu / wall * 100))%")
  exit(samplerSum == directSum ? 0 : 1)
}

RunLoop.main.run()
