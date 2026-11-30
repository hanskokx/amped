import AVFoundation
import Flutter
import MediaPlayer
import UIKit
import UniformTypeIdentifiers

#if canImport(DeclaredAgeRange)
  import DeclaredAgeRange
#endif

/// What the app asks of iOS itself, over the `amped/device` channel: the Music
/// library, the tracks of a folder picked in Files, and the user's age range.
final class AmpedDevicePlugin: NSObject, FlutterPlugin, UIDocumentPickerDelegate {
  private let channel: FlutterMethodChannel
  private var folderResult: FlutterResult?
  private var folderDestination = ""
  private var folderExtensions: Set<String> = []
  private var libraryObserver: NSObjectProtocol?

  private init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "amped/device", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(AmpedDevicePlugin(channel: channel), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let arguments = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "musicAccess":
      musicAccess(result)
    case "musicSongs":
      musicSongs(result)
    case "musicExport":
      musicExport(
        id: arguments["id"] as? String ?? "",
        folder: arguments["folder"] as? String ?? "", result)
    case "musicArtwork":
      musicArtwork(id: arguments["id"] as? String ?? "", result)
    case "ageRange":
      ageRange(result)
    case "openSettings":
      if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
      }
      result(nil)
    case "pickFolder":
      pickFolder(
        destination: arguments["destination"] as? String ?? "",
        extensions: arguments["extensions"] as? [String] ?? [], result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - The age range

  /// The user's age range from Apple's Declared Age Range API, which needs
  /// iOS 26 and the `com.apple.developer.declared-age-range` entitlement, and
  /// may show the system's prompt. Apple's terms allow using it only for
  /// age-appropriate content.
  ///
  /// The reply is a `status` of `shared` (with the inclusive `lower` and
  /// `upper` ages the range has), `declined`, `unavailable`, or `error` when
  /// asking again might work.
  private func ageRange(_ result: @escaping FlutterResult) {
    #if canImport(DeclaredAgeRange)
      if #available(iOS 26.0, *) {
        guard let presenter = topController() else {
          result(["status": "error"])
          return
        }
        Task { @MainActor in
          do {
            let response = try await AgeRangeService.shared.requestAgeRange(
              ageGates: 18, in: presenter)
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
            result(["status": Self.ageStatus(of: error)])
          }
        }
        return
      }
    #endif
    result(["status": "unavailable"])
  }

  /// The errors added in the 27 SDKs go by name, so older SDKs build this too.
  private static func ageStatus(of error: Error) -> String {
    switch String(describing: error) {
    case "network": return "error"
    case "declinedOnboarding": return "declined"
    default: return "unavailable"
    }
  }

  // MARK: - The Music library

  /// Asks for the library the first time; answers whether it may be read.
  private func musicAccess(_ result: @escaping FlutterResult) {
    MPMediaLibrary.requestAuthorization { status in
      DispatchQueue.main.async {
        if status == .authorized { self.watchLibrary() }
        result(status == .authorized)
      }
    }
  }

  private func watchLibrary() {
    guard libraryObserver == nil else { return }
    MPMediaLibrary.default().beginGeneratingLibraryChangeNotifications()
    libraryObserver = NotificationCenter.default.addObserver(
      forName: .MPMediaLibraryDidChange, object: nil, queue: .main
    ) { [weak self] _ in
      self?.channel.invokeMethod("musicChanged", arguments: nil)
    }
  }

  /// The songs that can be played: those on the device and not protected,
  /// which are the ones with an address to read them from.
  private func musicSongs(_ result: @escaping FlutterResult) {
    DispatchQueue.global(qos: .userInitiated).async {
      let songs: [[String: Any]] = (MPMediaQuery.songs().items ?? []).compactMap { item in
        guard item.assetURL != nil, !item.hasProtectedAsset else { return nil }
        var song: [String: Any] = [
          "id": String(item.persistentID),
          "duration": Int(item.playbackDuration * 1000),
          "track": item.albumTrackNumber,
          "disc": item.discNumber,
        ]
        if let title = item.title { song["title"] = title }
        if let artist = item.artist { song["artist"] = artist }
        if let album = item.albumTitle { song["album"] = album }
        if let genre = item.genre { song["genre"] = genre }
        return song
      }
      DispatchQueue.main.async { result(songs) }
    }
  }

  private func song(_ id: String) -> MPMediaItem? {
    guard let persistent = UInt64(id) else { return nil }
    let query = MPMediaQuery.songs()
    query.addFilterPredicate(
      MPMediaPropertyPredicate(
        value: NSNumber(value: persistent),
        forProperty: MPMediaItemPropertyPersistentID))
    return query.items?.first
  }

  /// Writes the song to a file the player can open: a library address can
  /// only be read through AVFoundation.
  private func musicExport(id: String, folder: String, _ result: @escaping FlutterResult) {
    guard let url = song(id)?.assetURL else {
      result(nil)
      return
    }
    let target = URL(fileURLWithPath: folder).appendingPathComponent("\(id).m4a")
    if FileManager.default.fileExists(atPath: target.path) {
      result(target.path)
      return
    }
    try? FileManager.default.createDirectory(
      atPath: folder, withIntermediateDirectories: true)
    let asset = AVURLAsset(url: url)
    // An AAC or Apple Lossless song is copied as it is; others are encoded.
    let copies = url.pathExtension.lowercased() == "m4a"
    guard
      let session = AVAssetExportSession(
        asset: asset,
        presetName: copies ? AVAssetExportPresetPassthrough : AVAssetExportPresetAppleM4A)
    else {
      result(nil)
      return
    }
    session.outputURL = target
    session.outputFileType = .m4a
    session.exportAsynchronously {
      DispatchQueue.main.async {
        if session.status == .completed {
          result(target.path)
        } else {
          try? FileManager.default.removeItem(at: target)
          result(nil)
        }
      }
    }
  }

  private func musicArtwork(id: String, _ result: @escaping FlutterResult) {
    let image = song(id)?.artwork?.image(at: CGSize(width: 600, height: 600))
    if let data = image?.pngData() {
      result(FlutterStandardTypedData(bytes: data))
    } else {
      result(nil)
    }
  }

  // MARK: - Folders

  private func pickFolder(
    destination: String, extensions: [String], _ result: @escaping FlutterResult
  ) {
    guard folderResult == nil, let presenter = topController() else {
      result(nil)
      return
    }
    folderResult = result
    folderDestination = destination
    folderExtensions = Set(extensions)
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder])
    picker.delegate = self
    presenter.present(picker, animated: true)
  }

  private func topController() -> UIViewController? {
    let window = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows)
      .first(where: \.isKeyWindow)
    var top = window?.rootViewController
    while let next = top?.presentedViewController { top = next }
    return top
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    folderResult?(nil)
    folderResult = nil
  }

  /// iOS lends the folder only while this runs, so its tracks are copied
  /// into the app, keeping the folders they are in.
  func documentPicker(
    _ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]
  ) {
    guard let result = folderResult else { return }
    folderResult = nil
    guard let folder = urls.first else {
      result(nil)
      return
    }
    let destination = URL(fileURLWithPath: folderDestination)
      .appendingPathComponent(folder.lastPathComponent)
    let extensions = folderExtensions
    DispatchQueue.global(qos: .userInitiated).async {
      let scoped = folder.startAccessingSecurityScopedResource()
      defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
      var copied: [String] = []
      var failed = 0
      let files = FileManager.default
      let root = folder.resolvingSymlinksInPath().path
      let walk = files.enumerator(
        at: folder, includingPropertiesForKeys: [.isRegularFileKey],
        options: [.skipsHiddenFiles])
      while let url = walk?.nextObject() as? URL {
        guard extensions.contains(url.pathExtension.lowercased()) else { continue }
        let path = url.resolvingSymlinksInPath().path
        let relative =
          path.hasPrefix(root + "/") ? String(path.dropFirst(root.count + 1)) : url.lastPathComponent
        let target = destination.appendingPathComponent(relative)
        var error: NSError?
        var done = false
        // Coordinated reading fetches a file that is still in the cloud.
        NSFileCoordinator().coordinate(readingItemAt: url, error: &error) { readable in
          do {
            try files.createDirectory(
              at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            let size = { (file: URL) in
              (try? files.attributesOfItem(atPath: file.path)[.size]) as? Int
            }
            if files.fileExists(atPath: target.path) {
              if size(target) == size(readable) {
                done = true
                return
              }
              try files.removeItem(at: target)
            }
            try files.copyItem(at: readable, to: target)
            done = true
          } catch {}
        }
        if done { copied.append(target.path) } else { failed += 1 }
      }
      copied.sort { $0.localizedStandardCompare($1) == .orderedAscending }
      DispatchQueue.main.async {
        result(["paths": copied, "failed": failed])
      }
    }
  }
}
