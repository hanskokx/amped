import "dart:async";
import "dart:io";

import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";
import "package:path_provider/path_provider.dart";

import "../player/player_state.dart";

/// The playlist and Media Library the app keeps between runs.
class PlaylistPersistence {
  PlaylistPersistence({
    required this._player,
    required this._store,
    required this._library,
    required this._videoLibrary,
    required this._savedPlaylists,
    required this._watchFolders,
  }) : _fileName = "Amped.m3u8";

  /// Keeps only the playlist, for the handheld app, which has no Media
  /// Library. It is saved as a `.pls` file, which names the files below its
  /// own folder relative to it: iOS moves the app's folder when it updates
  /// the app.
  PlaylistPersistence.playlistOnly(this._player, this._store)
    : _library = null,
      _videoLibrary = null,
      _savedPlaylists = null,
      _watchFolders = null,
      _fileName = "Amped.pls";

  final PlayerState _player;
  final KeyValueStore _store;
  final MediaLibrary? _library;
  final MediaLibrary? _videoLibrary;
  final SavedPlaylists? _savedPlaylists;
  final WatchFolders? _watchFolders;

  /// The playlist's file name in the settings folder.
  final String _fileName;

  /// Where the playlist is kept between runs (`Amped.m3u8` in the
  /// settings folder). A list saved as `the old playlist file`, its name before the
  /// rename, moves there.
  Future<String> _playlistPath() async {
    // TODO(any): Abstract out the directory, so that it can be mocked in tests.
    final Directory support = await getApplicationSupportDirectory();
    return "${support.path}/amped/$_fileName";
  }

  /// Where tags read from files are cached (`tags.sqlite` in the settings
  /// folder).
  static Future<String> _tagCachePath() async {
    // TODO(any): Abstract out the directory, so that it can be mocked in tests.
    final Directory support = await getApplicationSupportDirectory();
    return "${support.path}/amped/tags.sqlite";
  }

  /// Loads the Media Library from the tag cache's database.
  Future<void> restoreLibrary() async {
    // TODO(any): Pass in the TagCache instance, so that it can be mocked in tests.
    final TagCache? cache = _player.playlist.tagCache;
    if (cache == null) return;

    await _library?.open(cache);
    await _videoLibrary?.open(cache);
    await _savedPlaylists?.open(cache);
    await _watchFolders?.restore();
  }

  /// Saves the current entry and, when the list changed, the playlist, as
  /// `config_write` does on exit (`config_pilp`, `plneedsave`).
  Future<void> savePlaylist(Playlist playlist) async {
    try {
      await _store.setInt("amped.pl_position", playlist.current);

      // A save under way may still fail, and a quit must not cut it short.
      await playlist.pendingSaves;
      if (!playlist.modified) return;

      // TODO(any): Save the playlist in a background isolate, so that the UI doesn't freeze.
      // TODO(any): Pass in the directory to save to, so that the playlist can be saved in a different location (e.g. for "Save Playlist As..."), or to make it easier to test.
      final String path = await _playlistPath();
      await Directory(File(path).parent.path).create(recursive: true);
      final saved = await playlist.save(path);
      saved.fold(
        onSuccess: (_) {},
        onError: (_, _) => Arcane.log(
          "The playlist still counts as changed",
          level: Level.debug,
          module: "PlaylistPersistence",
          method: "savePlaylist",
        ),
      );
    } on Object catch (error) {
      // TODO(any): Show a dialog to the user, so that they know that the playlist could not be saved.
      Arcane.log(
        "Could not save the playlist",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "PlaylistPersistence",
      );
    }
  }

  /// Loads the playlist saved by the last run and makes its saved entry
  /// current, without playing it. Its titles come from the tag cache (the
  /// saved ones only show until then), and then every file is read again
  /// in the background so that tags changed since are picked up.
  Future<void> restorePlaylist() async {
    final Playlist playlist = _player.playlist;
    // TODO(any): Pass in the SqliteTagCache instance, so that it can be mocked in tests.
    playlist.tagCache ??= await SqliteTagCache.tryOpen(await _tagCachePath());
    try {
      // TODO(any): Pass in the directory to load from, so that the playlist can be loaded from a different location (e.g. for "Load Playlist..."), or to make it easier to test.
      final String path = await _playlistPath();
      // None is saved before the first run ends, which is no failure.
      if (!File(path).existsSync()) return;
      final loaded = await playlist.load(path, trustListTitles: false);
      loaded.fold(
        onSuccess: (hasEntries) {
          if (!hasEntries) return;
          final int position = _store.getInt("amped.pl_position") ?? 0;
          playlist.setCurrent(position.clamp(0, playlist.length - 1));
          unawaited(playlist.refreshAllTags());
        },
        onError: (_, _) => Arcane.log(
          "Started without the saved playlist",
          level: Level.debug,
          module: "PlaylistPersistence",
          method: "restorePlaylist",
        ),
      );
    } on Object catch (error) {
      Arcane.log(
        "Could not load the playlist",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "PlaylistPersistence",
      );
    }
  }
}
