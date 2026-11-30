import Cocoa
import FlutterMacOS
import Security

#if canImport(DeclaredAgeRange)
  import DeclaredAgeRange
#endif

/// The user's age range from Apple's Declared Age Range API, for the
/// `ageRange` call on the `amped/device` channel. Apple's terms allow using it
/// only for age-appropriate content.
///
/// The API needs macOS 26 and the `com.apple.developer.declared-age-range`
/// entitlement, which only a build signed with a provisioning profile may
/// carry: macOS kills an ad hoc signed app that claims it. A build without it
/// gets no signal.
///
/// The reply is a `status` of `shared` (with the inclusive `lower` and `upper`
/// ages the range has), `declined`, `unavailable`, or `error` when asking
/// again might work.
enum AgeRange {
  static func register(messenger: FlutterBinaryMessenger) -> FlutterMethodChannel {
    let channel = FlutterMethodChannel(name: "amped/device", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      if call.method == "ageRange" {
        request(result)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    return channel
  }

  private static func request(_ result: @escaping FlutterResult) {
    #if canImport(DeclaredAgeRange)
      if #available(macOS 26.0, *), isEntitled {
        // The system's prompt goes on the window the user is in.
        guard let window = NSApp.keyWindow ?? NSApp.mainWindow else {
          result(["status": "error"])
          return
        }
        Task { @MainActor in
          do {
            let response = try await AgeRangeService.shared.requestAgeRange(
              ageGates: 18, in: window)
            switch response {
            case .declinedSharing:
              result(["status": "declined"])
            case .sharing(let range):
              var reply: [String: Any] = ["status": "shared"]
              if let lower = range.lowerBound { reply["lower"] = lower }
              if let upper = range.upperBound { reply["upper"] = upper }
              result(reply)
            @unknown default:
              result(["status": "unavailable"])
            }
          } catch {
            result(["status": status(of: error)])
          }
        }
        return
      }
    #endif
    result(["status": "unavailable"])
  }

  /// Whether this build may ask. Without the entitlement the request can go
  /// unanswered rather than fail, so it must not be made.
  private static var isEntitled: Bool {
    guard let task = SecTaskCreateFromSelf(nil) else { return false }
    let key = "com.apple.developer.declared-age-range" as CFString
    return SecTaskCopyValueForEntitlement(task, key, nil) as? Bool == true
  }

  /// The errors added in the 27 SDKs go by name, so older SDKs build this too.
  private static func status(of error: Error) -> String {
    switch String(describing: error) {
    case "network": return "error"
    case "declinedOnboarding": return "declined"
    default: return "unavailable"
    }
  }
}
