import "package:flutter/services.dart";

/// What the app asks of the phone's own system, which the runners answer over
/// the `amped/device` channel.
class DeviceBridge {
  DeviceBridge([this.channel = const MethodChannel("amped/device")]);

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

  /// Shows the system's share sheet for the file at [path].
  Future<void> shareFile(String path) =>
      channel.invokeMethod<void>("shareFile", {"path": path});

  /// Lets the user save a copy of the file at [path]; whether they did.
  Future<bool> exportFile(String path) async =>
      await channel.invokeMethod<bool>("exportFile", {"path": path}) ?? false;

  /// Android: asks to read audio files, the first time; whether it may.
  Future<bool> audioAccess() async =>
      await channel.invokeMethod<bool>("audioAccess") ?? false;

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
