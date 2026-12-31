import "dart:async";
import "dart:io";

import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";

import "device_bridge.dart";
import "mobile_files.dart";

/// The id of the iOS Music library in a track's address.
const musicSourceId = "ios-music";

/// What the id of a folder's source starts with; the rest is its path.
const folderSourcePrefix = "folder:";

/// The music on the phone itself.
abstract class DeviceMusic extends ChangeNotifier {
  /// Reads the sources, asking for access the first time.
  Future<void> load();

  /// Looks again for what changed, such as while the app was out of sight.
  Future<void> rescan();
}

/// iOS: the Music library, which is there without being added. It changes
/// when the system says so.
class MusicAppLibrary extends DeviceMusic {
  MusicAppLibrary(this.bridge, {required this.exportFolder, this.onTracks}) {
    bridge.onMusicChanged = () => unawaited(rescan());
  }

  final DeviceBridge bridge;

  /// Where songs are written to be played.
  final Future<String> Function() exportFolder;

  /// Hears the songs as they are read, to keep their tags for the playlist.
  final void Function(List<TrackTags> tracks)? onTracks;

  final MediaLibrary library = MediaLibrary(
    accepts: (_) => true,
  );

  /// Whether the library may be read; null until the system was asked.
  bool? allowed;
  bool _reading = false;

  /// The exported songs, the newest last.
  final List<String> _exports = [];
  static const _exportsKept = 3;

  bool get reading => _reading;

  @override
  Future<void> load() async {
    try {
      final now = await bridge.musicAccess();
      final changed = now != allowed;
      allowed = now;
      if (changed) notifyListeners();
      if (now && library.isEmpty) await rescan();
    } on Object catch (error) {
      _log("Could not read the music library", error);
    }
  }

  @override
  Future<void> rescan() async {
    if (allowed != true || _reading) return;
    _reading = true;
    notifyListeners();
    try {
      final tracks = [
        for (final song in await bridge.musicSongs()) songTags(song),
      ];
      library.replaceWith(tracks);
      onTracks?.call(tracks);
    } on Object catch (error) {
      _log("Could not read the music library", error);
    } finally {
      _reading = false;
      notifyListeners();
    }
  }

  /// What the system says of a [song], as the library keeps it.
  static TrackTags songTags(Map<String, Object?> song) {
    int? positive(String key) => switch (song[key]) {
      final int value when value > 0 => value,
      _ => null,
    };
    final milliseconds = positive("duration");
    final genre = song["genre"] as String?;
    return TrackTags(
      SourceLocation.build(musicSourceId, "${song["id"]}"),
      title: song["title"] as String?,
      artist: song["artist"] as String?,
      album: song["album"] as String?,
      trackNumber: positive("track"),
      discNumber: positive("disc"),
      duration: milliseconds == null
          ? null
          : Duration(milliseconds: milliseconds),
      genres: [if (genre != null && genre.isNotEmpty) genre],
    );
  }

  /// A file of the song [id] to play. Throws when the system can't give one.
  Future<String> resolve(String id) async {
    final path = await bridge.musicExport(id, await exportFolder());
    if (path == null) {
      throw const RemoteAuthException.problem(SourceProblem.cannotReadSong);
    }
    _exports
      ..remove(path)
      ..add(path);
    while (_exports.length > _exportsKept) {
      final old = File(_exports.removeAt(0));
      if (old.existsSync()) await old.delete();
    }
    return path;
  }

  Future<Uint8List?> artwork(String id) => bridge.musicArtwork(id);

  static void _log(String message, Object error) => Arcane.log(
    message,
    metadata: {"error": "$error"},
    level: Level.warning,
    module: "MusicAppLibrary",
  );

  @override
  void dispose() {
    library.dispose();
    super.dispose();
  }
}

/// Android: the folders added to the Media Library, watched for changes.
/// The folders that take videos keep their videos in a library of their
/// own, beside the audio.
class FolderMusic extends DeviceMusic {
  FolderMusic(
    this.bridge, {
    required KeyValueStore store,
    MediaLibrary? library,
    MediaLibrary? videos,
  }) : library = library ?? MediaLibrary(accepts: isHandheldName),
       videos = videos ?? MediaLibrary.videos() {
    watched = WatchFolders(
      library: this.library,
      videos: this.videos,
      store: store,
    );
    this.library.addListener(_split);
    this.videos.addListener(_split);
    watched.addListener(_split);
  }

  final DeviceBridge bridge;

  /// The audio tracks of all the folders.
  final MediaLibrary library;

  /// The video files under the folders that take them.
  final MediaLibrary videos;
  late final WatchFolders watched;

  /// Each folder's own tracks, as its source lists them.
  final Map<String, MediaLibrary> _byFolder = {};
  final Map<String, MediaLibrary> _videosByFolder = {};

  List<String> get folders => watched.folders;

  MediaLibrary libraryOf(String folder) => _byFolder[folder] ??= MediaLibrary(
    accepts: isHandheldName,
  )..replaceWith(_under(folder));

  /// The video tracks of [folder], as its source lists them.
  MediaLibrary videoLibraryOf(String folder) =>
      _videosByFolder[folder] ??= MediaLibrary.videos()
        ..replaceWith(_videosUnder(folder));

  Iterable<TrackTags> _under(String folder) => [
    for (final track in library.tracks)
      if (track.path.startsWith("$folder/")) track,
  ];

  Iterable<TrackTags> _videosUnder(String folder) => [
    for (final track in videos.tracks)
      if (track.path.startsWith("$folder/")) track,
  ];

  void _split() {
    _byFolder.removeWhere((folder, _) => !folders.contains(folder));
    for (final MapEntry(:key, :value) in _byFolder.entries) {
      value.replaceWith(_under(key));
    }
    _videosByFolder.removeWhere((folder, _) => !folders.contains(folder));
    for (final MapEntry(:key, :value) in _videosByFolder.entries) {
      value.replaceWith(_videosUnder(key));
    }
    notifyListeners();
  }

  @override
  Future<void> load() async {
    try {
      await watched.restore();
      // Nothing to ask about until a folder was added. After that, the
      // folders outlive the permission: it is revoked by the system for an
      // app left unused, or by the user, and reading a file then fails with
      // "permission denied". Ask again for what the folders' kinds take,
      // and read the folders once it's back.
      if (folders.isNotEmpty) {
        var audio = false;
        var video = false;
        for (final folder in folders) {
          final kind = watched.kindFor(folder);
          if (kind.takesAudio) audio = true;
          if (kind.takesVideo) video = true;
        }
        if (await bridge.mediaAccess(audio: audio, video: video)) {
          await watched.rescan();
        }
      }
    } on Object catch (error) {
      Arcane.log(
        "Could not read the folders",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "FolderMusic",
      );
    }
  }

  @override
  Future<void> rescan() => watched.rescan();

  /// Adds [folder] and watches it.
  Future<void> add(String folder, {FolderKind kind = FolderKind.mixed}) =>
      watched.add(folder, kind: kind);

  /// Forgets [folder] and its tracks.
  Future<void> remove(String folder) async {
    final gone = [
      for (final track in _under(folder)) track.path,
      for (final track in _videosUnder(folder)) track.path,
    ];
    // A folder added inside another keeps what the other holds.
    await watched.remove(folder);
    final kept = [
      for (final path in gone)
        if (!folders.any((other) => path.startsWith("$other/"))) path,
    ];
    if (kept.isNotEmpty) {
      await library.remove(kept);
      await videos.remove(kept);
    }
    _split();
  }

  @override
  void dispose() {
    library.removeListener(_split);
    videos.removeListener(_split);
    watched
      ..removeListener(_split)
      ..dispose();
    for (final folder in _byFolder.values) {
      folder.dispose();
    }
    for (final folder in _videosByFolder.values) {
      folder.dispose();
    }
    library.dispose();
    videos.dispose();
    super.dispose();
  }
}

/// The sounds the app plays under [folder], in path order.
Future<List<String>> playableFilesIn(String folder) async {
  final found = <String>[];
  Future<void> walk(Directory directory) async {
    try {
      await for (final entity in directory.list(followLinks: false)) {
        final name = entity.path.split("/").last;
        if (name.startsWith(".")) continue;
        if (entity is Directory) {
          await walk(entity);
        } else if (entity is File && isHandheldName(entity.path)) {
          found.add(entity.path);
        }
      }
    } on FileSystemException catch (error) {
      Arcane.log(
        "Could not scan the folder",
        metadata: {"path": directory.path, "error": "$error"},
        level: Level.warning,
        module: "DeviceMusic",
      );
    }
  }

  await walk(Directory(folder));
  return found..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
}
