import "dart:async";
import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";

/// The playlist and Media Library the app keeps between runs.
class PlaylistPersistence {
  /// Keeps the playlist as `Amped.m3u8` in [directory], and what the Media
  /// Library holds in the tag cache. [openTagCache] opens that cache, and
  /// gives null when it can't.
  PlaylistPersistence({
    required this._playlist,
    required this._store,
    required this._directory,
    required this._openTagCache,
    required MediaLibrary this._library,
    required MediaLibrary this._videoLibrary,
    required SavedPlaylists this._savedPlaylists,
    required WatchFolders this._watchFolders,
  }) : _fileName = "Amped.m3u8";

  /// Keeps only the playlist, for the handheld app, which has no Media
  /// Library. It is saved as a `.pls` file, which names the files below its
  /// own folder relative to it: iOS moves the app's folder when it updates
  /// the app.
  PlaylistPersistence.playlistOnly({
    required this._playlist,
    required this._store,
    required this._directory,
    required this._openTagCache,
  }) : _library = null,
       _videoLibrary = null,
       _savedPlaylists = null,
       _watchFolders = null,
       _fileName = "Amped.pls";

  static const String _module = "PlaylistPersistence";
  static const String _positionKey = "amped.pl_position";

  final Playlist _playlist;
  final KeyValueStore _store;
  final Directory _directory;
  final Future<TagCache?> Function() _openTagCache;
  final MediaLibrary? _library;
  final MediaLibrary? _videoLibrary;
  final SavedPlaylists? _savedPlaylists;
  final WatchFolders? _watchFolders;

  /// The playlist's file name in [_directory].
  final String _fileName;

  /// The [Playlist.revision] that the saved list holds. A new playlist, which
  /// is empty, needs no saving.
  int _savedRevision = 0;

  /// Where the playlist is kept between runs.
  String get _playlistPath => "${_directory.path}/$_fileName";

  /// Loads the Media Library from the tag cache's database, when it is open.
  FutureResult<void, AppError> restoreLibrary() => Guard.run(
    () async {
      final TagCache? cache = _playlist.tagCache;
      if (cache == null) return;

      await _library?.open(cache);
      await _videoLibrary?.open(cache);
      await _savedPlaylists?.open(cache);
      await _watchFolders?.restore();
    },
    module: _module,
    method: "restoreLibrary",
  );

  /// Saves the current entry and, when the list is not the one last saved or
  /// restored here, the playlist, as `config_write` does on exit
  /// (`config_pilp`, `plneedsave`). Loading the playlist from another file, or
  /// saving it to one, does not make it the saved one.
  ///
  /// The playlist is written even if its current entry can't be saved, which
  /// is a failure all the same.
  FutureResult<void, AppError> savePlaylist() async {
    final Result<void, AppError> position = await Guard.run(
      () => _store.setInt(_positionKey, _playlist.current),
      module: _module,
      method: "savePlaylist",
    );
    final Result<void, AppError> list = await _saveList();
    return list.isFailure ? list : position;
  }

  FutureResult<void, AppError> _saveList() async {
    // A quit must not cut short a save under way, whichever file it writes.
    await _playlist.pendingSaves;
    if (_playlist.revision == _savedRevision) {
      return const Result<void, AppError>.ok(null);
    }

    final Result<void, AppError> created = await Guard.run(
      () => _directory.create(recursive: true),
      module: _module,
      method: "savePlaylist",
    );
    if (created.isFailure) return created;

    // TODO(any): Save the playlist in a background isolate, so that the UI doesn't freeze.
    // Read before the save, so that an edit made while the file is written is
    // left for the next one.
    final int revision = _playlist.revision;
    Arcane.log(
      "Saving the playlist",
      level: Level.debug,
      module: _module,
      method: "savePlaylist",
      metadata: {"entries": _playlist.length, "revision": revision},
    );
    final Result<void, AppError> written = await _playlist.save(_playlistPath);
    if (written.isSuccess) _savedRevision = revision;
    return written;
  }

  /// Loads the playlist saved by the last run and makes its saved entry
  /// current, without playing it. Its titles come from the tag cache (the
  /// saved ones only show until then), and then every file is read again
  /// in the background so that tags changed since are picked up.
  ///
  /// None is saved before the first run ends, which is no failure.
  FutureResult<void, AppError> restorePlaylist() async {
    _playlist.tagCache ??= await _openTagCache();
    if (!File(_playlistPath).existsSync()) {
      Arcane.log(
        "There is no saved playlist",
        level: Level.debug,
        module: _module,
        method: "restorePlaylist",
      );
      return const Result<void, AppError>.ok(null);
    }

    final Result<bool, AppError> loaded = await _playlist.load(
      _playlistPath,
      trustListTitles: false,
    );
    return loaded.mapValue(_restored);
  }

  /// Goes on from the saved list, now loaded.
  void _restored(bool hasEntries) {
    _savedRevision = _playlist.revision;
    Arcane.log(
      "Restored the playlist",
      level: Level.debug,
      module: _module,
      method: "restorePlaylist",
      metadata: {"entries": _playlist.length},
    );
    if (!hasEntries) return;

    // Read as it is, since getInt throws an Error for junk.
    final Object? position = _store.getValue(_positionKey);
    _playlist.setCurrent(
      position is int ? position.clamp(0, _playlist.length - 1) : 0,
    );
    unawaited(_playlist.refreshAllTags());
  }
}
