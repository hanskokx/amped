import "package:amped_device/amped_device.dart";
import "package:flutter/services.dart";

/// What the app asks of the phone's own system, which the runners answer over
/// the `amped/device` channel.
class DeviceBridge {
  DeviceBridge([this.channel = const MethodChannel(DeviceChannel.name)]);

  final MethodChannel channel;

  /// Called when the iOS Music library changes.
  VoidCallback? onMusicChanged;

  /// Called when another app asks Amped to open files while it runs.
  VoidCallback? onFilesOpened;

  void listen() {
    channel.setMethodCallHandler((call) async {
      if (call.method == "musicChanged") onMusicChanged?.call();
      if (call.method == "filesOpened") onFilesOpened?.call();
    });
  }

  /// The copies of the files other apps asked Amped to open, each given only
  /// once.
  Future<List<String>> takeOpenedFiles() async =>
      await channel.invokeListMethod<String>("takeOpenedFiles") ?? const [];

  /// Whether data is paid for on the connection, as on a mobile network. A
  /// phone that does not say is taken to be on one that is free.
  Future<bool> isMetered() async {
    try {
      return await channel.invokeMethod<bool>("isMetered") ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Whether this copy of the app is from Google Play or the App Store. A
  /// phone that does not say is taken to have one that is, so nothing meant
  /// for other copies reaches someone who got theirs from a store.
  Future<bool> fromStore() async {
    try {
      return await channel.invokeMethod<bool>("fromStore") ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return true;
    }
  }

  /// Android: opens the system's installer for the APK at [path]. Whether it
  /// opened. Android itself asks the user to allow this the first time.
  Future<bool> installApk(String path) async =>
      await channel.invokeMethod<bool>("installApk", {"path": path}) ?? false;

  /// Holds the phone awake for a cast, or lets it sleep: on Android the Wi-Fi
  /// and the processor, on iOS the screen.
  Future<void> setCastAwake(bool awake) =>
      channel.invokeMethod<void>("castAwake", {"awake": awake});

  /// The audio and video files the user picks. The `videos`, those with a
  /// name in [videoExtensions], are playlist locations: they are played where
  /// they are, not copied, and a content address carries the file's name after
  /// a `#`. The other `files` are copies the caller takes over and removes.
  /// `skipped` counts videos of a format Amped doesn't play, and `failed`
  /// the sounds that could not be copied.
  Future<({List<String> videos, List<String> files, int skipped, int failed})>
  pickMedia(
    Iterable<String> videoExtensions,
    Iterable<String> audioExtensions,
  ) async {
    final picked = await channel.invokeMapMethod<String, Object?>("pickMedia", {
      "videoExtensions": videoExtensions.toList(),
      "audioExtensions": audioExtensions.toList(),
    });
    List<String> list(String key) =>
        (picked?[key] as List<Object?>?)?.cast<String>() ?? const [];
    return (
      videos: list("videos"),
      files: list("files"),
      skipped: picked?["skipped"] as int? ?? 0,
      failed: picked?["failed"] as int? ?? 0,
    );
  }

  /// Asks for a folder of videos, to be read where it is from then on; null
  /// when none was picked.
  Future<({String id, String name})?> pickVideoFolder() async {
    final picked = await channel.invokeMapMethod<String, String>(
      "pickVideoFolder",
    );
    final id = picked?["id"];
    final name = picked?["name"];
    return id == null || name == null ? null : (id: id, name: name);
  }

  /// The videos in the folder [id] and those inside it, as playlist
  /// locations, with a name in [extensions]; null when it can't be read.
  Future<List<String>?> videoFolderFiles(
    String id,
    Iterable<String> extensions,
  ) => channel.invokeListMethod<String>("videoFolderFiles", {
    "id": id,
    "extensions": extensions.toList(),
  });

  /// Gives up the access to the folder [id].
  Future<void> forgetVideoFolder(String id) =>
      channel.invokeMethod<void>("forgetVideoFolder", {"id": id});

  /// iOS: where picked videos that were renamed or moved are now, by the path
  /// they were picked at.
  Future<Map<String, String>> movedVideos() async {
    try {
      return await channel.invokeMapMethod<String, String>("movedVideos") ??
          const {};
    } on MissingPluginException {
      return const {};
    }
  }

  /// Holds the screen on for a video, or lets it sleep.
  Future<void> setVideoAwake(bool awake) =>
      channel.invokeMethod<void>("videoAwake", {"awake": awake});

  /// iOS: turns the screen down as far as is useful, or back to where it was.
  Future<void> setScreenDim(bool dim) =>
      channel.invokeMethod<void>("screenDim", {"dim": dim});

  /// iOS: shows the system's list of the outputs to play on, AirPlay among
  /// them; whether it opened.
  Future<bool> showRoutePicker() async =>
      await channel.invokeMethod<bool>("showRoutePicker") ?? false;

  /// Shows the system's share sheet for the file at [path].
  Future<void> shareFile(String path) =>
      channel.invokeMethod<void>("shareFile", {"path": path});

  /// Android: asks to read the audio, the videos or both in shared storage,
  /// the first time; whether it may.
  Future<bool> mediaAccess({bool audio = true, bool video = false}) async =>
      await channel.invokeMethod<bool>("mediaAccess", {
        "audio": audio,
        "video": video,
      }) ??
      false;

  /// Android: makes a writable app-owned copy of [path], asking the user for
  /// folder access when needed. The copy must be committed or discarded.
  Future<({String path, bool needsCommit})> prepareTagWrite(String path) async {
    final reply = await channel.invokeMapMethod<String, Object?>(
      "prepareTagWrite",
      {"path": path},
    );
    final stagedPath = reply?["path"];
    final needsCommit = reply?["needsCommit"];
    if (stagedPath is! String || needsCommit is! bool) {
      throw const FormatException("Invalid Android tag-write response");
    }
    return (path: stagedPath, needsCommit: needsCommit);
  }

  /// Android: copies an edited app-owned file back to its shared-storage file.
  Future<void> commitTagWrite(String path, String stagedPath) =>
      channel.invokeMethod<void>("commitTagWrite", {
        "path": path,
        "stagedPath": stagedPath,
      });

  /// Android: discards the temporary copy made for a tag write.
  Future<void> cancelTagWrite(String stagedPath) =>
      channel.invokeMethod<void>("cancelTagWrite", {"stagedPath": stagedPath});

  /// iOS: asks to read the Music library, the first time; whether it may.
  Future<bool> musicAccess() async =>
      await channel.invokeMethod<bool>("musicAccess") ?? false;

  /// iOS: the songs of the Music library that can be played.
  Future<List<Map<String, Object?>>> musicSongs() async => [
    for (final song
        in await channel.invokeListMethod<Map<Object?, Object?>>(
              "musicSongs",
            ) ??
            const <Map<Object?, Object?>>[])
      song.cast<String, Object?>(),
  ];

  /// iOS: writes the song [id] to a file in [folder] and returns its path, or
  /// null when it can't be read.
  Future<String?> musicExport(String id, String folder) =>
      channel.invokeMethod<String>("musicExport", {
        "id": id,
        "folder": folder,
      });

  Future<Uint8List?> musicArtwork(String id) =>
      channel.invokeMethod<Uint8List>("musicArtwork", {"id": id});

  /// A JPEG frame of the video at [path], a content address or a file path,
  /// or null when no frame could be read.
  Future<Uint8List?> videoFrame(String path) async {
    try {
      return await channel.invokeMethod<Uint8List>("videoFrame", {
        "path": path,
      });
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// iOS: asks for a folder in Files and copies its files with [extensions]
  /// under [destination]. Null when none was picked; `failed` counts the
  /// files that couldn't be copied.
  Future<({List<String> paths, int failed})?> pickFolder(
    String destination,
    Iterable<String> extensions,
  ) async {
    final reply = await channel.invokeMapMethod<String, Object?>("pickFolder", {
      "destination": destination,
      "extensions": [...extensions],
    });
    if (reply == null) return null;
    return (
      paths: (reply["paths"] as List<Object?>? ?? const []).cast<String>(),
      failed: reply["failed"] as int? ?? 0,
    );
  }

  /// Opens the app's page in the system's settings.
  Future<void> openSettings() => channel.invokeMethod<void>("openSettings");
}
