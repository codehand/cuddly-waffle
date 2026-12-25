import Foundation

/// The temperature sensors of the Mac: every one that answers, with its name
/// and what it says in degrees Celsius.
///
/// Four of the six functions this needs are not in Apple's headers;
/// docs/decisions/temperature.md says why they are used all the same. So none
/// of them is linked. All six are looked up by name while the app runs, and
/// when one is missing, or macOS gives no client, no sensor or no value, the
/// answer is empty and nothing else happens: the app starts and samples as
/// before, and shows what ProcessInfo.thermalState says, which is public.
///
/// It only reads. Which sensors count, and which values are impossible, is
/// decided in Dart (lib/ui/temperature_model.dart), where tests reach it.
///
/// Free of Flutter on purpose, like BackgroundSampler: a plain swiftc harness
/// runs the same code (test/temperature_sensors_test.dart).
enum TemperatureSensors {

  /// Apple's own page of sensors, the temperature sensors on it, and the kind
  /// of event that carries a temperature.
  private static let matching: [String: Int] = [
    "PrimaryUsagePage": 0xff00,
    "PrimaryUsage": 5,
  ]
  private static let temperatureEvent: Int64 = 15
  private static let temperatureField: Int32 = 15 << 16

  private typealias CreateClient =
    @convention(c) (CFAllocator?) -> Unmanaged<AnyObject>?
  private typealias SetMatching =
    @convention(c) (AnyObject, CFDictionary) -> Void
  private typealias CopyServices =
    @convention(c) (AnyObject) -> Unmanaged<CFArray>?
  private typealias CopyProperty =
    @convention(c) (AnyObject, CFString) -> Unmanaged<AnyObject>?
  private typealias CopyEvent =
    @convention(c) (AnyObject, Int64, Int32, Int64) -> Unmanaged<AnyObject>?
  private typealias FloatValue = @convention(c) (AnyObject, Int32) -> Double

  private struct Functions {
    let createClient: CreateClient
    let setMatching: SetMatching
    let copyServices: CopyServices
    let copyProperty: CopyProperty
    let copyEvent: CopyEvent
    let floatValue: FloatValue
  }

  /// Finds a function of IOKit by its name; nil when this macOS has none of
  /// that name. A variable so that the harness of the tests can take one
  /// away, as an update of macOS might; set it before the first reading.
  static var lookUp: (String) -> UnsafeMutableRawPointer? = { name in
    // RTLD_DEFAULT when the framework cannot be opened by its path.
    let handle =
      dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY)
      ?? UnsafeMutableRawPointer(bitPattern: -2)
    return dlsym(handle, name)
  }

  /// All six, or nothing: half of them are of no use.
  private static let functions: Functions? = {
    func find<Function>(_ name: String, as type: Function.Type) -> Function? {
      guard let address = lookUp(name) else { return nil }
      return unsafeBitCast(address, to: type)
    }
    guard
      let createClient = find(
        "IOHIDEventSystemClientCreate", as: CreateClient.self),
      let setMatching = find(
        "IOHIDEventSystemClientSetMatching", as: SetMatching.self),
      let copyServices = find(
        "IOHIDEventSystemClientCopyServices", as: CopyServices.self),
      let copyProperty = find(
        "IOHIDServiceClientCopyProperty", as: CopyProperty.self),
      let copyEvent = find("IOHIDServiceClientCopyEvent", as: CopyEvent.self),
      let floatValue = find("IOHIDEventGetFloatValue", as: FloatValue.self)
    else { return nil }
    return Functions(
      createClient: createClient, setMatching: setMatching,
      copyServices: copyServices, copyProperty: copyProperty,
      copyEvent: copyEvent, floatValue: floatValue)
  }()

  /// One client for as long as the app runs. Only the queue that reads
  /// touches it.
  private static var client: AnyObject?

  /// Every sensor that gave a value now, as channel-safe values: name and
  /// celsius. Empty when the functions, the client or the sensors are missing.
  /// The values come as macOS gives them, also the impossible ones.
  ///
  /// About 60 ms for the 51 sensors of a Mac mini M1. Call it from one serial
  /// queue, never from the main thread.
  static func read() -> [[String: Any]] {
    guard let functions else { return [] }
    if client == nil {
      guard let created = functions.createClient(kCFAllocatorDefault)
      else { return [] }
      let made = created.takeRetainedValue()
      functions.setMatching(made, matching as CFDictionary)
      client = made
    }
    guard let client,
      let services = functions.copyServices(client)?.takeRetainedValue()
        as? [AnyObject]
    else { return [] }

    var sensors: [[String: Any]] = []
    for service in services {
      guard
        let name = functions.copyProperty(service, "Product" as CFString)?
          .takeRetainedValue() as? String,
        let event = functions.copyEvent(service, temperatureEvent, 0, 0)?
          .takeRetainedValue()
      else { continue }
      sensors.append([
        "name": name,
        "celsius": functions.floatValue(event, temperatureField),
      ])
    }
    return sensors
  }
}
