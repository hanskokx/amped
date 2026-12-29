import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";

import "device_bridge.dart";

/// A folder of videos the user picked. Its videos are played where they are.
class VideoFolder {
  VideoFolder(this.id, this.name);

  /// What the system knows it by: its `content:` address on Android, the path
  /// it was picked at on iOS.
  final String id;
  final String name;

  final MediaLibrary library = MediaLibrary.videos();

  /// Whether it could be read the last time it was looked at.
  bool reachable = true;
}

/// The video folders of a phone, listed in the Media Library's Videos
/// section. Each is picked with the system's folder picker, which grants the
/// access to it, so no permission to read the phone's videos is asked for.
class VideoFolders extends ChangeNotifier {
  VideoFolders(this.bridge, {required this.store});

  static const String _key = "amped.video_folders";

  final DeviceBridge bridge;
  final KeyValueStore store;

  final List<VideoFolder> _folders = [];
  List<VideoFolder> get folders => List.unmodifiable(_folders);

  /// Restores the folders and reads them.
  Future<void> load() async {
    if (_folders.isEmpty) {
      for (final saved in store.getStringList(_key) ?? const <String>[]) {
        final break_ = saved.indexOf("\n");
        if (break_ <= 0) continue;
        _folders.add(
          VideoFolder(
            saved.substring(0, break_),
            saved.substring(break_ + 1),
          ),
        );
      }
      if (_folders.isNotEmpty) notifyListeners();
    }
    await rescan();
  }

  /// Reads every folder again.
  Future<void> rescan() async {
    for (final folder in folders) {
      await _read(folder);
    }
  }

  /// Asks for a folder and adds it. Returns whether one was picked.
  Future<bool> add() async {
    try {
      final picked = await bridge.pickVideoFolder();
      if (picked == null) return false;
      var folder = _folders.where((f) => f.id == picked.id).firstOrNull;
      if (folder == null) {
        folder = VideoFolder(picked.id, picked.name);
        _folders.add(folder);
        await _save();
        notifyListeners();
      }
      await _read(folder);
      return true;
    } on Object catch (error) {
      _log("Could not add the video folder", error);
      return false;
    }
  }

  Future<void> remove(String id) async {
    _folders.removeWhere((folder) => folder.id == id);
    await _save();
    notifyListeners();
    try {
      await bridge.forgetVideoFolder(id);
    } on Object catch (error) {
      _log("Could not give the video folder back", error);
    }
  }

  Future<void> _read(VideoFolder folder) async {
    List<String>? found;
    try {
      found = await bridge.videoFolderFiles(
        folder.id,
        Playlist.videoExtensions,
      );
    } on Object catch (error) {
      _log("Could not read the video folder", error);
    }
    folder.reachable = found != null;
    folder.library.replaceWith([
      for (final location in found ?? const <String>[])
        TrackTags(location, title: _title(location)),
    ]);
    notifyListeners();
  }

  /// The file's name without its extension; a content address has it after
  /// the `#`.
  static String _title(String location) {
    final name = location.startsWith("content://")
        ? Uri.decodeComponent(location.split("#").last)
        : location.split("/").last;
    final dot = name.lastIndexOf(".");
    return dot > 0 ? name.substring(0, dot) : name;
  }

  Future<void> _save() => store.setStringList(_key, [
    for (final folder in _folders) "${folder.id}\n${folder.name}",
  ]);

  static void _log(String message, Object error) => Arcane.log(
    message,
    metadata: {"error": "$error"},
    level: Level.warning,
    module: "VideoFolders",
  );
}
