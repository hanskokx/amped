import Network
import AVFoundation
import AVKit
import Flutter
import MediaPlayer
import UIKit
import UniformTypeIdentifiers

/// What the app asks of iOS itself, over the `amped/device` channel: the Music
/// library, the tracks of a folder picked in Files, and sharing and opening
/// files.
final class AmpedDevicePlugin: NSObject, FlutterPlugin, UIDocumentPickerDelegate,
  AVRoutePickerViewDelegate
{
  private let channel: FlutterMethodChannel
  private var folderResult: FlutterResult?
  private var folderDestination = ""
  private var folderExtensions: Set<String> = []
  private var libraryObserver: NSObjectProtocol?
  private var routePicker: AVRoutePickerView?
  private var routePickerResult: FlutterResult?
  /// The screen's brightness before it was dimmed; nil while it is not.
  private var brightnessBefore: CGFloat?

  /// Copies of the files other apps asked Amped to open, until Dart takes
  /// them. They can come before the engine does.
  private static var openedFiles: [String] = []
  private static weak var instance: AmpedDevicePlugin?

  private init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "amped/device", binaryMessenger: registrar.messenger())
    let plugin = AmpedDevicePlugin(channel: channel)
    instance = plugin
    registrar.addMethodCallDelegate(plugin, channel: channel)
    openPickedVideos()
    openVideoFolders()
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
    case "openSettings":
      if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
      }
      result(nil)
    case "showRoutePicker":
      showRoutePicker(result)
    case "castAwake":
      // A locked iPhone suspends the app, which ends the cast's files.
      castAwake = arguments["awake"] as? Bool ?? false
      keepScreenOn()
      result(nil)
    case "videoAwake":
      videoAwake = arguments["awake"] as? Bool ?? false
      keepScreenOn()
      result(nil)
    case "screenDim":
      screenDim(arguments["dim"] as? Bool ?? false)
      result(nil)
    case "isMetered":
      isMetered(result)
    case "fromStore":
      // A copy signed for one person's devices carries its provisioning
      // profile, as a sideloaded one does. The App Store takes it out.
      result(
        Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision") == nil)
    case "takeOpenedFiles":
      result(Self.openedFiles)
      Self.openedFiles = []
    case "shareFile":
      shareFile(path: arguments["path"] as? String ?? "", result)
    case "movedVideos":
      result(Self.moved)
    case "pickVideoFolder":
      pickVideoFolder(result)
    case "videoFolderFiles":
      videoFolderFiles(
        id: arguments["id"] as? String ?? "",
        extensions: arguments["extensions"] as? [String] ?? [], result)
    case "forgetVideoFolder":
      forgetVideoFolder(id: arguments["id"] as? String ?? "")
      result(nil)
    case "videoFrame":
      videoFrame(path: arguments["path"] as? String ?? "", result)
    case "pickMedia":
      pickMedia(
        videoExtensions: arguments["videoExtensions"] as? [String] ?? [],
        audioExtensions: arguments["audioExtensions"] as? [String] ?? [], result)
    case "pickFolder":
      pickFolder(
        destination: arguments["destination"] as? String ?? "",
        extensions: arguments["extensions"] as? [String] ?? [], result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private var castAwake = false
  private var videoAwake = false

  /// The screen stays on while either of them asks.
  private func keepScreenOn() {
    UIApplication.shared.isIdleTimerDisabled = castAwake || videoAwake
  }

  private func screenDim(_ dim: Bool) {
    if dim {
      if brightnessBefore == nil { brightnessBefore = UIScreen.main.brightness }
      UIScreen.main.brightness = 0.01
    } else if let before = brightnessBefore {
      UIScreen.main.brightness = before
      brightnessBefore = nil
    }
  }

  /// Whether the path out is one data is paid for on: cellular, or a hotspot.
  private func isMetered(_ result: @escaping FlutterResult) {
    let monitor = NWPathMonitor()
    monitor.pathUpdateHandler = { path in
      monitor.cancel()
      monitor.pathUpdateHandler = nil
      DispatchQueue.main.async { result(path.isExpensive) }
    }
    monitor.start(queue: DispatchQueue.global(qos: .utility))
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

  // MARK: - AirPlay

  /// Opens the system's list of outputs. Only its own button can, so one is
  /// put in the middle of the window, unseen, and pressed. Answers whether the
  /// list opened. The Simulator has none, though it reports presenting one.
  private func showRoutePicker(_ result: @escaping FlutterResult) {
    #if targetEnvironment(simulator)
      result(false)
    #else
      presentRoutePicker(result)
    #endif
  }

  private func presentRoutePicker(_ result: @escaping FlutterResult) {
    answerRoutePicker(false)
    routePicker?.removeFromSuperview()
    let window = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows)
      .first { $0.isKeyWindow }
    guard let window else { return result(false) }
    let picker = AVRoutePickerView(
      frame: CGRect(x: window.bounds.midX, y: window.bounds.midY, width: 1, height: 1))
    picker.delegate = self
    picker.tintColor = .clear
    picker.activeTintColor = .clear
    window.addSubview(picker)
    routePicker = picker
    routePickerResult = result
    let button = picker.subviews.compactMap { $0 as? UIButton }.first
    button?.sendActions(for: .touchUpInside)
    DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self, weak picker] in
      // A later press has its own picker and its own answer.
      if let self, self.routePicker === picker { self.answerRoutePicker(false) }
    }
  }

  private func answerRoutePicker(_ opened: Bool) {
    routePickerResult?(opened)
    routePickerResult = nil
  }

  func routePickerViewWillBeginPresentingRoutes(_ routePickerView: AVRoutePickerView) {
    answerRoutePicker(true)
  }

  func routePickerViewDidEndPresentingRoutes(_ routePickerView: AVRoutePickerView) {
    routePickerView.removeFromSuperview()
    if routePicker === routePickerView { routePicker = nil }
  }

  // MARK: - Files

  /// Copies the files at `urls`, which iOS lends only for now, and tells Dart
  /// they are there to take.
  static func open(_ urls: [URL]) {
    let files = FileManager.default
    var added = false
    for url in urls where url.isFileURL {
      let scoped = url.startAccessingSecurityScopedResource()
      defer { if scoped { url.stopAccessingSecurityScopedResource() } }
      // A folder each, so that files of one name don't meet.
      let folder = files.temporaryDirectory
        .appendingPathComponent("amped_opened")
        .appendingPathComponent(UUID().uuidString)
      let target = folder.appendingPathComponent(url.lastPathComponent)
      do {
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        try files.copyItem(at: url, to: target)
      } catch {
        NSLog("Amped could not open %@: %@", url.lastPathComponent, "\(error)")
        continue
      }
      // iOS leaves its own copy in the app's Inbox.
      if url.deletingLastPathComponent().lastPathComponent == "Inbox" {
        try? files.removeItem(at: url)
      }
      openedFiles.append(target.path)
      added = true
    }
    if added { instance?.channel.invokeMethod("filesOpened", arguments: nil) }
  }

  private func shareFile(path: String, _ result: @escaping FlutterResult) {
    guard let presenter = topController() else {
      result(FlutterError(code: "no_window", message: nil, details: nil))
      return
    }
    let sheet = UIActivityViewController(
      activityItems: [URL(fileURLWithPath: path)], applicationActivities: nil)
    // An iPad shows it in a popover, which needs somewhere to be.
    if let popover = sheet.popoverPresentationController {
      popover.sourceView = presenter.view
      popover.sourceRect = CGRect(
        x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 0, height: 0)
      popover.permittedArrowDirections = []
    }
    presenter.present(sheet, animated: true)
    result(nil)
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

  // MARK: - Videos

  private var mediaResult: FlutterResult?
  private var videoExtensions: Set<String> = []

  /// The bookmarks of the videos played where they are, by their path.
  private static let videoBookmarks = "amped.picked_videos"
  private static var moved: [String: String] = [:]

  /// iOS lets the app read a picked file again only through its bookmark,
  /// which has to be opened on each launch.
  private static func openPickedVideos() {
    let defaults = UserDefaults.standard
    let saved = defaults.dictionary(forKey: videoBookmarks) as? [String: Data] ?? [:]
    var kept: [String: Data] = [:]
    moved = [:]
    for (path, bookmark) in saved {
      var stale = false
      guard
        let url = try? URL(
          resolvingBookmarkData: bookmark, bookmarkDataIsStale: &stale)
      else {
        // Deleted, or its provider is gone for now.
        kept[path] = bookmark
        continue
      }
      _ = url.startAccessingSecurityScopedResource()
      kept[path] = stale ? (try? url.bookmarkData()) ?? bookmark : bookmark
      // Renamed or moved since: the playlist still names the old path.
      if url.path != path {
        moved[path] = url.path
        kept[url.path] = kept[path]
      }
    }
    defaults.set(kept, forKey: videoBookmarks)
  }

  private var videoFolderResult: FlutterResult?

  /// The bookmarks of the video folders, by the path each was picked at.
  private static let folderBookmarks = "amped.video_folder_bookmarks"
  /// The folders that could be opened, by that path.
  private static var openFolders: [String: URL] = [:]

  /// Like picked videos, a folder is read again through its bookmark, opened
  /// on each launch.
  private static func openVideoFolders() {
    let defaults = UserDefaults.standard
    var saved = defaults.dictionary(forKey: folderBookmarks) as? [String: Data] ?? [:]
    openFolders = [:]
    for path in saved.keys { _ = openFolder(path, &saved) }
    defaults.set(saved, forKey: folderBookmarks)
  }

  /// Opens the folder picked at [path] through its bookmark; nil while it
  /// can't be, as when its drive or provider is away.
  private static func openFolder(_ path: String, _ saved: inout [String: Data]) -> URL? {
    var stale = false
    guard let bookmark = saved[path],
      let url = try? URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &stale)
    else { return nil }
    _ = url.startAccessingSecurityScopedResource()
    openFolders[path] = url
    if stale { saved[path] = (try? url.bookmarkData()) ?? bookmark }
    // The playlist may name files at the folder's old path.
    if url.path != path { moved[path + "/"] = url.path + "/" }
    return url
  }

  private func pickVideoFolder(_ result: @escaping FlutterResult) {
    guard videoFolderResult == nil, mediaResult == nil, folderResult == nil,
      let presenter = topController()
    else {
      result(nil)
      return
    }
    videoFolderResult = result
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder])
    picker.delegate = self
    presenter.present(picker, animated: true)
  }

  private func videoFolderPicked(_ url: URL, _ result: FlutterResult) {
    // Held until the app closes, for its videos to be played.
    _ = url.startAccessingSecurityScopedResource()
    guard let bookmark = try? url.bookmarkData() else {
      result(
        FlutterError(
          code: "pick_video_folder", message: "No access to the folder could be kept.",
          details: nil))
      return
    }
    var saved =
      UserDefaults.standard.dictionary(forKey: Self.folderBookmarks) as? [String: Data] ?? [:]
    saved[url.path] = bookmark
    UserDefaults.standard.set(saved, forKey: Self.folderBookmarks)
    Self.openFolders[url.path] = url
    result(["id": url.path, "name": url.lastPathComponent])
  }

  private func videoFolderFiles(
    id: String, extensions: [String], _ result: @escaping FlutterResult
  ) {
    var opened = Self.openFolders[id]
    if opened == nil {
      // It may be back since the app started.
      var saved =
        UserDefaults.standard.dictionary(forKey: Self.folderBookmarks) as? [String: Data] ?? [:]
      opened = Self.openFolder(id, &saved)
      UserDefaults.standard.set(saved, forKey: Self.folderBookmarks)
    }
    guard let folder = opened else {
      result(nil)
      return
    }
    let wanted = Set(extensions)
    DispatchQueue.global(qos: .userInitiated).async {
      var found: [String]?
      let files = FileManager.default
      if (try? folder.checkResourceIsReachable()) == true,
        let walk = files.enumerator(
          at: folder, includingPropertiesForKeys: [.isRegularFileKey],
          options: [.skipsHiddenFiles])
      {
        var videos: [String] = []
        while let url = walk.nextObject() as? URL {
          if wanted.contains(url.pathExtension.lowercased()) { videos.append(url.path) }
        }
        found = videos
      }
      DispatchQueue.main.async { result(found) }
    }
  }

  /// A JPEG frame of the video at [path], for the library to show when a
  /// video has no poster. Nil when no frame could be read.
  private func videoFrame(path: String, _ result: @escaping FlutterResult) {
    // Reading a frame decodes video, off the main thread. The file is one
    /// the app holds open, a picked video or one of a picked folder.
    DispatchQueue.global(qos: .userInitiated).async {
      let asset = AVURLAsset(url: URL(fileURLWithPath: path))
      let generator = AVAssetImageGenerator(asset: asset)
      generator.appliesPreferredTrackTransform = true
      generator.maximumSize = CGSize(width: 960, height: 960)
      var data: Data?
      do {
        let frame = try generator.copyCGImage(at: .zero, actualTime: nil)
        data = UIImage(cgImage: frame).jpegData(compressionQuality: 0.85)
      } catch {
        // Gone, no longer granted, or not a video.
        NSLog("Amped could not read a frame of %@", path)
      }
      DispatchQueue.main.async {
        if let data {
          result(FlutterStandardTypedData(bytes: data))
        } else {
          result(nil)
        }
      }
    }
  }

  private func forgetVideoFolder(id: String) {
    var saved =
      UserDefaults.standard.dictionary(forKey: Self.folderBookmarks) as? [String: Data] ?? [:]
    saved[id] = nil
    UserDefaults.standard.set(saved, forKey: Self.folderBookmarks)
    Self.openFolders.removeValue(forKey: id)?.stopAccessingSecurityScopedResource()
  }

  private func pickMedia(
    videoExtensions: [String], audioExtensions: [String], _ result: @escaping FlutterResult
  ) {
    guard mediaResult == nil, folderResult == nil, let presenter = topController() else {
      result(nil)
      return
    }
    mediaResult = result
    self.videoExtensions = Set(videoExtensions)
    // iOS counts few of them as movies, .mkv not among them, so each
    // extension is asked for too. Nor as audio are Monkey's Audio and the
    // other formats the video engine decodes.
    let types = [UTType.audio, .movie]
      + (videoExtensions + audioExtensions).compactMap { UTType(filenameExtension: $0) }
    // Not as copies: a video is played where it is.
    let picker = UIDocumentPickerViewController(
      forOpeningContentTypes: types, asCopy: false)
    picker.allowsMultipleSelection = true
    picker.delegate = self
    presenter.present(picker, animated: true)
  }

  /// Videos are bookmarked where they are; sounds are copied for the app to
  /// take over.
  private func mediaPicked(_ urls: [URL], _ result: @escaping FlutterResult) {
    let extensions = videoExtensions
    var videos: [String] = []
    var sounds: [URL] = []
    var saved =
      UserDefaults.standard.dictionary(forKey: Self.videoBookmarks) as? [String: Data] ?? [:]
    var skipped = 0
    var failed = 0
    for url in urls {
      if extensions.contains(url.pathExtension.lowercased()) {
        // Held until the app closes, for the playlist to play it.
        _ = url.startAccessingSecurityScopedResource()
        if let bookmark = try? url.bookmarkData() { saved[url.path] = bookmark }
        videos.append(url.path)
      } else if UTType(filenameExtension: url.pathExtension)?.conforms(to: .movie) == true {
        skipped += 1
      } else {
        sounds.append(url)
      }
    }
    UserDefaults.standard.set(saved, forKey: Self.videoBookmarks)
    // Reading fetches a file that is still in the cloud.
    DispatchQueue.global(qos: .userInitiated).async {
      let files = FileManager.default
      let staging = files.temporaryDirectory.appendingPathComponent("picked")
      // What a pick long ago left behind; a recent one may still be copying.
      let stale = Date(timeIntervalSinceNow: -24 * 60 * 60)
      let left =
        (try? files.contentsOfDirectory(
          at: staging, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
      for old in left {
        let changed = try? old.resourceValues(forKeys: [.contentModificationDateKey])
        if (changed?.contentModificationDate ?? .distantPast) < stale {
          try? files.removeItem(at: old)
        }
      }
      var copies: [String] = []
      for url in sounds {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let folder = staging.appendingPathComponent(UUID().uuidString)
        let copy = folder.appendingPathComponent(url.lastPathComponent)
        var error: NSError?
        var done = false
        NSFileCoordinator().coordinate(readingItemAt: url, error: &error) { readable in
          do {
            try files.createDirectory(at: folder, withIntermediateDirectories: true)
            try files.copyItem(at: readable, to: copy)
            done = true
          } catch {}
        }
        if done { copies.append(copy.path) } else { failed += 1 }
      }
      DispatchQueue.main.async {
        result(["videos": videos, "files": copies, "skipped": skipped, "failed": failed])
      }
    }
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
    mediaResult?(nil)
    mediaResult = nil
    videoFolderResult?(nil)
    videoFolderResult = nil
  }

  /// iOS lends the folder only while this runs, so its tracks are copied
  /// into the app, keeping the folders they are in.
  func documentPicker(
    _ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]
  ) {
    if let result = videoFolderResult {
      videoFolderResult = nil
      if let folder = urls.first {
        videoFolderPicked(folder, result)
      } else {
        result(nil)
      }
      return
    }
    if let result = mediaResult {
      mediaResult = nil
      mediaPicked(urls, result)
      return
    }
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
