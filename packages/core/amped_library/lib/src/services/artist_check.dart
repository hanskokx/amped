import "dart:async";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_tags/amped_tags.dart" show foldArtistName;
import "package:flutter/foundation.dart";

import "../cache/tag_cache.dart";
import "../classes/artist_names.dart";

/// Finds out, one name at a time in the background, which runs of a tag's
/// collaborators are really one artist, and keeps the answers. It notifies as
/// each arrives.
class ArtistCheck extends ChangeNotifier {
  ArtistCheck({
    required this._lookup,
    required this._store,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// The check the app splits names with; none in tests and in the
  /// background refresh.
  static ArtistCheck? shared;

  /// How long a name that was not an artist's is taken at its word.
  static const Duration recheckAfter = Duration(days: 180);

  final Future<Result<bool, AppError>> Function(String name) _lookup;
  final ArtistNameStore? Function() _store;
  final DateTime Function() _now;

  final Map<String, ArtistAnswer> _answers = {};
  final Map<String, _Run> _queue = {};
  final Set<String> _seen = {};
  Future<void>? _loading;
  Future<void>? _running;
  bool _enabled = false;
  bool _loaded = false;
  bool? _splitAmpersands;
  bool _failed = false;
  bool _asking = false;
  int _checked = 0;
  int _revision = 0;

  /// Whether the user lets names be sent to be checked.
  bool get enabled => _enabled;

  set enabled(bool value) {
    if (value == _enabled) return;
    _enabled = value;
    _failed = false;
    _seen.clear();
    _queue.clear();
    _splitAmpersands = null;
    _revision++;
    notifyListeners();
  }

  /// Whether the answers kept from before have been read.
  bool get loaded => _loaded;

  /// Changes whenever names may split differently.
  int get revision => _revision;

  /// Whether names are being asked about.
  bool get running => _running != null;

  /// How many names this run has asked about.
  int get checked => _checked;

  /// How many names this run asks about.
  int get total => _checked + _queue.length + (_asking ? 1 : 0);

  /// Whether [run] is known to be one artist's name; never while disabled.
  bool isArtist(String run) => _enabled && _known(foldArtistName(run));

  bool _known(String key) => _answers[key]?.known ?? false;

  /// Asks about what the artist [tags] would split, where the answer is not
  /// already kept. Completes when there is nothing left to ask. After a
  /// failure, only a tag not seen before starts it again.
  Future<void> check(
    Iterable<String> tags, {
    required bool splitAmpersands,
  }) async {
    if (!_enabled) return;
    await _load();
    if (!_enabled) return;
    final all = tags.toSet();
    final unseen = all.difference(_seen);
    _seen.addAll(unseen);
    final resplit = splitAmpersands != _splitAmpersands;
    _splitAmpersands = splitAmpersands;
    if (_failed && unseen.isEmpty && !resplit) return;
    // A tag already looked at is split again only when it may split
    // otherwise, or a failure dropped what was queued.
    for (final tag in resplit || _failed ? all : unseen) {
      _add(tag, splitAmpersands: splitAmpersands);
    }
    _failed = false;
    if (_queue.isEmpty) return;
    await (_running ??= _drain());
  }

  void _add(String tag, {required bool splitAmpersands}) {
    final longer = <String>[];
    for (final name in ArtistNames.candidates(
      tag,
      splitAmpersands: splitAmpersands,
    )) {
      final key = foldArtistName(name);
      final containers = [
        for (final other in longer)
          if (other.length > key.length && other.contains(key)) other,
      ];
      longer.add(key);
      final answer = _answers[key];
      if (answer != null &&
          (answer.known ||
              _now().difference(answer.checkedAt) < recheckAfter)) {
        continue;
      }
      (_queue[key] ??= _Run(name)).containers.add(containers);
    }
  }

  Future<void> _load() async {
    final store = _store();
    if (store == null) return;
    await (_loading ??= store.artistNames().then(
      (answers) {
        _answers.addAll(answers);
        _settle();
      },
      onError: (Object error) {
        _loading = null;
        _logStoreFailure(error);
        _settle();
      },
    ));
  }

  void _settle() {
    _loaded = true;
    _revision++;
    notifyListeners();
  }

  // The type alone: a database's message can quote the name it was given.
  void _logStoreFailure(Object error) => Arcane.log(
    "The artist names' database failed",
    metadata: {"error": "${error.runtimeType}"},
    level: Level.warning,
  );

  Future<void> _drain() async {
    _checked = 0;
    // So that `running` is set before the first of the notifications.
    await null;
    notifyListeners();
    while (_enabled && _queue.isNotEmpty) {
      final key = _queue.keys.first;
      final run = _queue.remove(key)!;
      // Every tag it is in has it inside a longer name already known.
      if (run.containers.every((longer) => longer.any(_known))) continue;
      _asking = true;
      final result = await _lookup(run.name);
      _asking = false;
      if (!result.isSuccess) {
        _failed = true;
        _queue.clear();
        break;
      }
      final answer = (known: result.value, checkedAt: _now().toUtc());
      _answers[key] = answer;
      if (answer.known) _revision++;
      await _store()
          ?.saveArtistName(
            key,
            known: answer.known,
            checkedAt: answer.checkedAt,
          )
          .then((_) {}, onError: _logStoreFailure);
      _checked++;
      notifyListeners();
    }
    _running = null;
    notifyListeners();
  }
}

/// A name waiting to be asked about.
class _Run {
  _Run(this.name);

  /// As a tag writes it.
  final String name;

  /// For each tag it is in, the longer runs there that hold it.
  final List<List<String>> containers = [];
}
