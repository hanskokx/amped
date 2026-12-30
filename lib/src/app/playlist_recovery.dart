import "dart:async";
import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";

import "unreadable_list.dart";

/// The copy of the playlist's unsaved changes, for a run that ends without
/// saving them. It is written while the app runs and deleted when the playlist
/// is saved, so one that is there at a start holds what the last run lost.
///
/// It is never loaded without asking: one of its entries may be what crashed
/// the app.
class PlaylistRecovery {
  /// Keeps the copy of [playlist] as `Amped.recovery.m3u8` in [directory], and
  /// its current entry in [store]. One that is there now waits for an answer.
  PlaylistRecovery({
    required Playlist playlist,
    required KeyValueStore store,
    required Directory directory,
  }) : this._(
         playlist,
         store,
         File("${directory.path}/Amped.recovery.m3u8"),
       );

  PlaylistRecovery._(this._playlist, this._store, this._copy)
    : _isWaiting = _copy.existsSync();

  static const String _module = "PlaylistRecovery";
  static const String _positionKey = "amped.pl_recovery_position";

  final Playlist _playlist;
  final KeyValueStore _store;
  final File _copy;

  /// Whether a copy from an earlier run waits for [recover] or [discard].
  /// Until then it is neither overwritten nor deleted.
  bool get isWaiting => _isWaiting;
  bool _isWaiting;

  /// The [Playlist.revision] that the saved list holds, as [saved] was told.
  int _savedRevision = 0;

  /// The [Playlist.revision] that the copy holds.
  int _copyRevision = 0;

  bool _isWatching = false;
  Duration _delay = Duration.zero;

  /// Runs from the first change that is not in the copy until it is written.
  Timer? _timer;

  /// Done when every write and deletion of the copy begun so far has ended,
  /// well or not.
  Future<void> _writing = Future<void>.value();

  /// Copies the playlist [delay] after it changes, and now if it differs from
  /// the saved list. The delay counts from the first change of several, as
  /// changes can go on for minutes.
  void watch({Duration delay = const Duration(seconds: 5)}) {
    if (_isWatching) return;
    _isWatching = true;
    _delay = delay;
    _playlist.addListener(_changed);
    _changed();
  }

  /// Stops watching. The copy stays.
  void dispose() {
    _isWatching = false;
    _playlist.removeListener(_changed);
    _timer?.cancel();
    _timer = null;
  }

  /// Whether the playlist has changes that a copy should hold and doesn't.
  bool get _needsCopy =>
      !_isWaiting &&
      _playlist.revision != _savedRevision &&
      _playlist.revision != _copyRevision;

  void _changed() {
    if (_timer != null || !_needsCopy) return;
    _timer = Timer(_delay, () {
      _timer = null;
      unawaited(_inTurn(_copyChanges));
    });
  }

  /// Runs [step] once those before it have ended.
  Future<T> _inTurn<T>(Future<T> Function() step) async {
    final Future<void> before = _writing;
    final Completer<void> done = Completer<void>();
    _writing = done.future;
    await before;
    try {
      return await step();
    } finally {
      done.complete();
    }
  }

  Future<void> _copyChanges() async {
    if (!_needsCopy) return;
    final Result<void, AppError> written = await _write();
    written.fold(
      onSuccess: (_) {},
      onError: (_, _) => Arcane.log(
        "Leaving the copy for the next change",
        level: Level.debug,
        module: _module,
        method: "watch",
      ),
    );
  }

  FutureResult<void, AppError> _write() async {
    // Read before the save, so that an edit made while the file is written is
    // left for the next copy.
    final int revision = _playlist.revision;
    Arcane.log(
      "Copying the unsaved playlist",
      level: Level.debug,
      module: _module,
      method: "watch",
      metadata: {"entries": _playlist.length, "revision": revision},
    );
    final Result<void, AppError> prepared = await Guard.run(
      () async {
        await _copy.parent.create(recursive: true);
        await _store.setInt(_positionKey, _playlist.current);
      },
      module: _module,
      method: "watch",
    );
    if (prepared.isFailure) return prepared;

    final Result<void, AppError> written = await _playlist.save(_copy.path);
    if (written.isSuccess) _copyRevision = revision;
    return written;
  }

  /// Replaces the playlist with the copy that waits and makes its entry
  /// current, without starting or stopping playback. The copy stays until the
  /// playlist is saved, or goes at once if there is nothing to save.
  ///
  /// One that can't be read is a failure. It is kept under another name, and
  /// the playlist is left as it was.
  FutureResult<void, AppError> recover() async {
    final Result<bool, AppError> loaded = await _playlist.load(
      _copy.path,
      trustListTitles: false,
    );
    if (loaded.isFailure) return _setAside(loaded);

    final Result<void, AppError> recovered = loaded.mapValue(_recovered);
    // An empty copy, over a playlist that was empty when it was last saved.
    if (_playlist.revision == _savedRevision) return _delete("recover");
    return recovered;
  }

  /// Stops asking about the copy, which gave [failure] when it was read. It
  /// goes on waiting when it can't be renamed.
  FutureResult<void, AppError> _setAside(Result<void, AppError> failure) async {
    final Result<void, AppError> renamed = await Guard.run(
      () => UnreadableList.setAside(_copy),
      module: _module,
      method: "recover",
    );
    if (renamed.isSuccess) _isWaiting = false;
    return failure;
  }

  /// Goes on from the copy, now loaded.
  void _recovered(bool hasEntries) {
    _isWaiting = false;
    _copyRevision = _playlist.revision;
    Arcane.log(
      "Recovered the playlist",
      level: Level.debug,
      module: _module,
      method: "recover",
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

  /// Deletes the copy that waits. One that can't be deleted goes on waiting.
  FutureResult<void, AppError> discard() async {
    final Result<void, AppError> deleted = await _delete("discard");
    if (deleted.isSuccess) _isWaiting = false;
    return deleted;
  }

  /// Takes note that the saved list holds the playlist as it was at
  /// [revision], and deletes the copy, unless it waits for an answer or holds
  /// later changes.
  FutureResult<void, AppError> saved(int revision) {
    _savedRevision = revision;
    return _inTurn(() async {
      if (_isWaiting || _copyRevision > _savedRevision) {
        return const Result<void, AppError>.ok(null);
      }
      return _delete("saved");
    });
  }

  FutureResult<void, AppError> _delete(String method) => Guard.run(
    () async {
      // The file last: while it is there, the copy is.
      await _store.remove(_positionKey);
      if (await _copy.exists()) await _copy.delete();
    },
    module: _module,
    method: method,
  );
}
