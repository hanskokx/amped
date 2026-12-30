import "dart:async";
import "dart:collection";
import "dart:io";
import "dart:isolate";
import "dart:math";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart" as core;
import "package:amped_core/amped_core.dart"
    show AppError, FutureResult, Guard, NotFoundError;
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:audio_metadata_reader/audio_metadata_reader.dart";
import "package:flutter/foundation.dart";
import "package:path/path.dart" as p;

import "../contracts/station_names.dart";
import "playlist_file.dart";

/// One playlist entry: a local file or a URL.
class PlaylistEntry implements ClassicPlaylistEntry {
  PlaylistEntry(this.location) : title = _defaultTitle(location);

  /// The file path or URL.
  final String location;

  /// Whether the file is on a watched folder that can't be reached now (a
  /// network share that is not mounted): it is shown greyed out.
  @override
  bool unavailable = false;

  /// The display title: "Artist - Title" from the tags when available,
  /// otherwise the file name without its extension (the classic player's default title
  /// format).
  @override
  String title;

  /// What a playing station says is on now (its `StreamTitle`, usually
  /// "Artist - Title"), shown in place of [title] while it plays; the entry
  /// keeps [title] (the station's name from the playlist file) and this is
  /// never saved. Null when the entry isn't a playing station.
  String? streamTitle;

  /// The title of what is playing on this entry: [streamTitle] while a
  /// station sends one, otherwise [title].
  String get playingTitle => streamTitle ?? title;

  /// Whether [title] came from a playlist file (`#EXTINF`, `TitleN=`); the
  /// original keeps such "cached" titles instead of re-reading the tags.
  bool titleFromList = false;

  /// The tag fields, once read (for the OS media session).
  String? artist;
  String? album;
  String? trackTitle;

  /// The genres from the tags, once read (empty when there are none).
  List<String> genres = const [];

  /// The track and disc numbers from the tags, once read (for the album
  /// sorts).
  int? trackNumber;
  int? discNumber;

  /// The track length, once known (from the tags or the decoder).
  @override
  Duration? duration;

  /// The bitrate in kbps and sample rate in Hz, once known.
  int? bitrate;
  int? sampleRate;

  /// The number of audio channels, once known (lights the main window's
  /// mono or stereo indicator).
  @override
  int? channels;

  /// Whether this entry's tags have been read (or tried), from the tag
  /// cache or the file, or are being read.
  bool _tagsRead = false;

  /// Whether this entry has been looked up in the tag cache.
  bool _cacheChecked = false;

  /// Counts the tag reads started for this entry, so that only the latest
  /// one's tags are applied.
  int _tagReadId = 0;

  /// The read of this entry's tags, once started.
  Future<void>? _tagsReading;

  bool get isUrl => location.contains("://");

  /// Whether this is a track of a remote source (`amped-source://`), whose
  /// tags the tag cache holds though it is no file.
  bool get isSource => SourceLocation.isSource(location);

  /// Whether a [Playlist] reads this entry's tags: files, and source tracks
  /// from the cache. Streams have none.
  bool get hasTags => !isUrl || isSource;

  /// Whether a saved list records [title]: always with a length, and without
  /// one, as a station is, when it says more than the location does. A saved
  /// title is kept over the tags, so a stand-in isn't saved.
  bool get savesTitle => duration != null || title != _defaultTitle(location);

  static String _defaultTitle(String location) {
    final remote = RemoteLocation.tryParse(location);
    if (remote != null && remote.name.isNotEmpty) {
      final dot = remote.name.lastIndexOf(".");
      return dot > 0 ? remote.name.substring(0, dot) : remote.name;
    }
    // Android names a picked file after the `#` of its address.
    final hash = location.indexOf("#");
    final picked = location.startsWith("content://") && hash >= 0;
    if (!picked && location.contains("://")) return location;
    final name = picked
        ? Uri.decodeComponent(location.substring(hash + 1))
        : location.split(Platform.pathSeparator).last;
    final dot = name.lastIndexOf(".");
    return dot > 0 ? name.substring(0, dot) : name;
  }
}

/// How [Playlist.sort] orders entries (the MISC > Sort list menu).
enum PlaylistSort {
  title,
  fileName,
  path,

  /// By artist tag.
  artist,

  /// By album tag, then disc and track number.
  album,

  /// By artist tag, then album, then disc and track number.
  artistAlbum;

  /// Whether this sort needs the entries' tags.
  bool get usesTags => index >= artist.index;
}

/// The playlist: entries, the current entry, and the selection, with the
/// editing operations of the original playlist editor.
class Playlist extends ChangeNotifier implements ClassicPlaylist {
  /// [random] drives shuffle picks and Randomize list (tests pass a seeded
  /// one).
  ///
  /// [tagCache] keeps the tags read from files, so each file is read once.
  Playlist({Random? random, this.tagCache, RemoteFiles? remoteFiles})
    : _random = random ?? Random(),
      _remoteFiles = remoteFiles ?? RemoteFiles.shared;

  /// Lists the folders on network shares.
  final RemoteFiles _remoteFiles;

  /// Where tags read from files are kept between runs. Entries with a
  /// cached row take their tags from it, and their files are not touched;
  /// only the others are read, and their tags are added. Null when there is
  /// none (or it failed), and every file is read.
  TagCache? tagCache;

  /// How the stream entries take the name of the station that plays at
  /// their address, when the app has one to offer. Set before entries are
  /// added, like [tagCache].
  StationNames? stationNames;

  static const Set<String> audioExtensions = MediaFiles.audioExtensions;
  static const Set<String> decodedExtensions = MediaFiles.decodedExtensions;
  static const Set<String> videoExtensions = MediaFiles.videoExtensions;
  static const Set<String> listExtensions = MediaFiles.listExtensions;

  final List<PlaylistEntry> _entries = [];
  final Set<int> _selected = {};
  int _current = -1;

  /// Whether the current entry was picked with [setCurrent] (played, skipped
  /// to, or restored) rather than defaulted to the first entry.
  bool _currentChosen = false;
  final Random _random;

  /// Grows whenever the entries change, by loading a list too. Whoever saves
  /// the playlist compares it with the one it last saved (`plneedsave`).
  /// Moving the current entry, selecting or saving does not count.
  int get revision => _revision;
  int _revision = 0;

  @override
  List<PlaylistEntry> get entries => List.unmodifiable(_entries);

  /// The entry at [index], without copying the whole list as [entries] does.
  /// Anything that visits entries one index at a time (the modern skins ask
  /// for every entry on each rebuild) must use this, or it costs a copy of
  /// the playlist per entry.
  PlaylistEntry entryAt(int index) => _entries[index];

  /// Whether the entry at [index] is selected, without copying [selected].
  bool isSelected(int index) => _selected.contains(index);

  @override
  int get length => _entries.length;

  @override
  bool get isEmpty => _entries.isEmpty;

  /// The index of the current entry, or -1 when there is none.
  @override
  int get current => _current;

  @override
  PlaylistEntry? get currentEntry =>
      _current >= 0 && _current < _entries.length ? _entries[_current] : null;

  /// Whether there is a current entry that was picked, not just defaulted to
  /// the first entry when the playlist was filled.
  bool get hasChosenCurrent => _currentChosen && _current >= 0;

  @override
  Set<int> get selected => Set.unmodifiable(_selected);

  static String extensionOf(String path) => MediaFiles.extensionOf(path);

  static const Set<String> systemAudioExtensions =
      MediaFiles.systemAudioExtensions;

  /// Whether SoLoud plays [systemAudioExtensions] itself: on a phone or
  /// tablet.
  static bool get soLoudPlaysSystemAudio => MediaFiles.soLoudPlaysSystemAudio;
  static set soLoudPlaysSystemAudio(bool value) =>
      MediaFiles.soLoudPlaysSystemAudio = value;

  static bool isAudio(String path) => MediaFiles.isAudio(path);
  static bool needsDecoder(String path) => MediaFiles.needsDecoder(path);
  static bool playsInVideoEngine(String path) =>
      MediaFiles.playsInVideoEngine(path);
  static bool isVideo(String path) => MediaFiles.isVideo(path);
  static bool isPlayable(String path) => MediaFiles.isPlayable(path);
  static bool isList(String path) => MediaFiles.isList(path);

  // --- Adding ---------------------------------------------------------------

  /// Appends [locations]: audio and video files and URLs as entries, folders
  /// as their audio and video files (recursively, in path order), and playlist files as their
  /// contents. Returns the index of the first added entry, or -1.
  ///
  /// Titles a playlist file records are kept as they are, like the
  /// original's cached `#EXTINF` titles, unless [trustListTitles] is false:
  /// then they only show until the tags are read.
  Future<int> add(
    Iterable<String> locations, {
    bool trustListTitles = true,
  }) async {
    var first = -1;
    final watch = Stopwatch()..start();
    var total = 0;
    if (_addsRunning++ == 0) _addFound = 0;
    notifyListeners();
    try {
      for (final location in locations) {
        final started = watch.elapsedMilliseconds;
        var found = 0;
        await _expand(location, (items) {
          found += items.length;
          _addFound += items.length;
          final index = _append(items, trustListTitles: trustListTitles);
          if (first < 0) first = index;
        });
        total += found;
        Arcane.log(
          "Added entries from a location",
          metadata: {
            "entries": found,
            "location": location,
            "elapsedMs": watch.elapsedMilliseconds - started,
          },
          level: Level.info,
          module: "Playlist",
        );
      }
    } finally {
      _addsRunning--;
      notifyListeners();
    }
    if (total > 0) {
      Arcane.log(
        "Added entries",
        metadata: {"entries": total, "elapsedMs": watch.elapsedMilliseconds},
        level: Level.info,
        module: "Playlist",
      );
    }
    return first;
  }

  /// Appends [items] as entries and queues their tags and, for the streams
  /// whose title is still their address, their station names, to be read.
  /// Returns the index of the first one.
  int _append(List<ListItem> items, {required bool trustListTitles}) {
    final first = _entries.length;
    final added = [
      for (final item in items)
        PlaylistEntry(item.location)
          ..duration = item.duration
          ..titleFromList =
              trustListTitles && item.title != null && item.title!.isNotEmpty
          ..title = item.title != null && item.title!.isNotEmpty
              ? item.title!
              : PlaylistEntry._defaultTitle(item.location),
    ];
    _entries.addAll(added);
    if (_current < 0) {
      _current = first;
      _currentChosen = false;
    }
    _revision++;
    notifyListeners();
    _readTags(added);
    _queueStationNames(added);
    return first;
  }

  int _addsRunning = 0;
  int _addFound = 0;

  /// The number of entries found so far while files, folders or playlist
  /// files are being added; null when nothing is being added.
  @override
  int? get addingCount => _addsRunning > 0 ? _addFound : null;

  /// How many files a folder scan collects before appending them, or, when
  /// it is slow, how long it waits.
  static const _addBatchSize = 500;
  static const _addBatchInterval = Duration(milliseconds: 250);

  /// Replaces the playlist with [locations] and makes the first one current.
  /// Returns whether anything was added.
  Future<bool> replace(
    Iterable<String> locations, {
    bool trustListTitles = true,
  }) async {
    clear();
    return await add(locations, trustListTitles: trustListTitles) >= 0;
  }

  /// Marks the entries for which [isOffline] holds as unavailable, and
  /// tells the listeners when that changed any.
  void refreshAvailability(bool Function(String location) isOffline) {
    var changed = false;
    for (final entry in _entries) {
      final offline = isOffline(entry.location);
      if (entry.unavailable != offline) {
        entry.unavailable = offline;
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  /// Replaces the playlist with the playlist file at [path] (Load list).
  /// The list amped saved itself on exit is loaded with [trustListTitles]
  /// false, since the tag cache knows its files' tags better than its titles
  /// do.
  ///
  /// Returns whether the list held any entries: an empty one is no failure.
  /// One that is missing (a [NotFoundError]) or can't be read is, and leaves
  /// the playlist as it was.
  FutureResult<bool, AppError> load(
    String path, {
    bool trustListTitles = true,
  }) => Guard.run(
    () async {
      await _checkReadable(path);
      return replace([path], trustListTitles: trustListTitles);
    },
    module: "Playlist",
    method: "load",
    map: (exception) => exception is PathNotFoundException
        ? NotFoundError("$exception", cause: exception)
        : null,
  );

  /// Fails when the file at [path] can't be opened or, for a playlist file,
  /// is not text: [readList] makes an empty list of such a file.
  static Future<void> _checkReadable(String path) async {
    final file = File(path);
    if (isList(path)) {
      await file.readAsString();
    } else {
      await (await file.open()).close();
    }
  }

  /// Hands the items [location] stands for to [found], in batches: a folder
  /// as its audio and video files, recursively in path order, as they are
  /// found, so a large folder fills the list while it is scanned.
  Future<void> _expand(
    String location,
    void Function(List<ListItem> items) found,
  ) async {
    final remote = RemoteLocation.tryParse(location);
    if (remote != null) {
      final items = await _expandRemote(remote);
      if (items.isNotEmpty) found(items);
    } else if (location.contains("://")) {
      found([ListItem(location)]);
    } else if (await FileSystemEntity.isDirectory(location)) {
      final pending = <ListItem>[];
      final lap = Stopwatch()..start();
      final folders = <String>[];
      void flush() {
        if (pending.isEmpty) return;
        found(List.of(pending));
        pending.clear();
        lap.reset();
      }

      await _scanFolder(location, (path) {
        pending.add(ListItem(path));
        if (pending.length >= _addBatchSize ||
            lap.elapsed >= _addBatchInterval) {
          flush();
        }
      }, folders);
      flush();
      Arcane.log(
        "Scanned folders",
        metadata: {"folders": folders.length, "location": location},
        level: Level.info,
        module: "Playlist",
      );
    } else if (isList(location)) {
      final items = await readList(location);
      if (items.isNotEmpty) found(items);
    } else if (isPlayable(location)) {
      found([ListItem(location)]);
    }
  }

  /// Walks [folder] in path order, calling [onFile] for each playable file
  /// and noting every folder in [folders]. Unreadable folders are skipped.
  Future<void> _scanFolder(
    String folder,
    void Function(String path) onFile,
    List<String> folders,
  ) async {
    folders.add(folder);
    final List<FileSystemEntity> children;
    try {
      children = await Directory(folder).list().toList();
    } on FileSystemException catch (error) {
      Arcane.log(
        "Could not scan the folder",
        metadata: {"folder": folder, "error": "$error"},
        level: Level.warning,
        module: "Playlist",
      );
      return;
    }
    children.sort(
      (a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()),
    );
    for (final child in children) {
      if (child is File) {
        if (isPlayable(child.path)) onFile(child.path);
      } else if (child is Directory) {
        await _scanFolder(child.path, onFile, folders);
      }
    }
  }

  /// A file on a network share is one entry; a folder there (a URL ending
  /// in a slash, or a name that isn't a file) is the playable files in it
  /// and below it. A folder that can't be read adds nothing.
  Future<List<ListItem>> _expandRemote(RemoteLocation remote) async {
    if (!remote.looksLikeFolder && isPlayable(remote.name)) {
      return [ListItem(remote.toString())];
    }
    try {
      if (!remote.looksLikeFolder && isList(remote.name)) {
        // The list is copied here, then read; what it names is looked up
        // on the share it came from.
        final copy = await _remoteFiles.fetch(remote.toString());
        return await readList(copy, resolve: remote.sibling);
      }
      final files = await _remoteFiles.listFiles(remote.toString(), isPlayable);
      return [for (final file in files) ListItem(file)];
    } on Object catch (error) {
      Arcane.log(
        "Could not open the source",
        metadata: {"source": remote.display, "error": "$error"},
        level: Level.warning,
        module: "Playlist",
      );
      return const [];
    }
  }

  /// How many files one background tag read covers. Small, so that tags
  /// show up steadily even for a long list on a slow (network) volume.
  static const _tagBatchSize = 16;

  /// How many entries one tag cache lookup covers: enough that a long list
  /// gets its cached tags in a few round trips.
  static const _cacheBatchSize = 500;

  /// Entries whose tags are still to be looked up in the cache, in order.
  final Queue<PlaylistEntry> _tagQueue = Queue();

  /// Entries the cache had no tags for, still to be read from their files.
  final Queue<PlaylistEntry> _fileQueue = Queue();
  bool _readingTags = false;

  /// Queues [entries] to have their titles, durations, bitrates and sample
  /// rates read in the background: first from the tag cache, a large batch
  /// at a time, then the rest from their files, a small batch at a time, the
  /// current entry first.
  void _readTags(List<PlaylistEntry> entries) {
    final queued = entries.where((entry) => entry.hasTags).toList();
    _tagsTotal += queued.length;
    _tagQueue.addAll(queued);
    if (!_readingTags) unawaited(_drainTagQueue());
  }

  /// Entries queued for tag reading since the queue was last empty, and how
  /// many of them are done, for the log.
  int _tagsTotal = 0;
  int _tagsDone = 0;
  int _tagFileBatches = 0;
  final Stopwatch _tagWatch = Stopwatch();

  Future<void> _drainTagQueue() async {
    _readingTags = true;
    _tagWatch
      ..reset()
      ..start();
    try {
      while (_tagQueue.isNotEmpty || _fileQueue.isNotEmpty) {
        if (_tagQueue.isNotEmpty) {
          final batch = <PlaylistEntry>[];
          while (batch.length < _cacheBatchSize && _tagQueue.isNotEmpty) {
            final entry = _tagQueue.removeFirst();
            if (!entry._tagsRead) batch.add(entry);
          }
          final misses = await _takeCached(batch);
          // A source track the cache knows nothing about has no file to read.
          _fileQueue.addAll(misses.where((entry) => !entry.isSource));
          _tagsDone += batch.length - misses.length;
          Arcane.log(
            "Tag cache lookup",
            metadata: {
              "done": _tagsDone,
              "total": _tagsTotal,
              "misses": misses.length,
              "batch": batch.length,
            },
            level: Level.info,
            module: "Playlist",
          );
          continue;
        }
        final batch = <PlaylistEntry>[];
        final current = currentEntry;
        if (current != null && !current.isUrl && !current._tagsRead) {
          batch.add(current);
        }
        while (batch.length < _tagBatchSize && _fileQueue.isNotEmpty) {
          final entry = _fileQueue.removeFirst();
          if (!entry._tagsRead && !identical(entry, current)) batch.add(entry);
        }
        if (batch.isNotEmpty) {
          await _readTagsOf(batch);
          _tagsDone += batch.length;
          if (++_tagFileBatches % 10 == 0 || _fileQueue.isEmpty) {
            Arcane.log(
              "Reading tags",
              metadata: {
                "done": _tagsDone,
                "total": _tagsTotal,
                "batch": _tagFileBatches,
              },
              level: Level.info,
              module: "Playlist",
            );
          }
        }
      }
      if (_tagsTotal > 0) {
        Arcane.log(
          "Read tags",
          metadata: {
            "entries": _tagsTotal,
            "elapsedMs": _tagWatch.elapsedMilliseconds,
          },
          level: Level.info,
          module: "Playlist",
        );
      }
    } finally {
      _tagsTotal = _tagsDone = _tagFileBatches = 0;
      _readingTags = false;
    }
  }

  /// The cached tags of those of [entries] not yet looked up, by path, a
  /// batch at a time. A failing cache is dropped, so files are read instead.
  Future<Map<String, TrackTags>> _lookUp(List<PlaylistEntry> entries) async {
    final unchecked = [
      for (final entry in entries)
        if (!entry._cacheChecked) entry,
    ];
    final rows = <String, TrackTags>{};
    for (var start = 0; start < unchecked.length; start += _cacheBatchSize) {
      final cache = tagCache;
      if (cache == null) break;
      final batch = unchecked.sublist(
        start,
        min(start + _cacheBatchSize, unchecked.length),
      );
      try {
        rows.addAll(
          await cache.lookup([for (final entry in batch) entry.location]),
        );
      } on Object catch (error) {
        _dropTagCache(error);
      }
    }
    for (final entry in unchecked) {
      entry._cacheChecked = true;
    }
    return rows;
  }

  /// Applies the cached tags of those of [entries] not yet read; returns the
  /// rest, which the cache had no tags for.
  Future<List<PlaylistEntry>> _takeCached(List<PlaylistEntry> entries) async {
    final rows = await _lookUp(entries);
    final misses = <PlaylistEntry>[];
    var applied = false;
    for (final entry in entries) {
      if (entry._tagsRead) continue; // Read meanwhile.
      final row = rows[entry.location];
      if (row == null) {
        misses.add(entry);
        continue;
      }
      entry._tagsRead = true;
      _applyTags(entry, row);
      applied = true;
    }
    if (applied) notifyListeners();
    return misses;
  }

  /// Applies the cached tags of the source tracks among [entries] (the
  /// whole playlist when null) that don't have theirs yet: the cache gets a
  /// source's rows as it loads, maybe after the playlist was filled.
  Future<void> takeSourceTags([List<PlaylistEntry>? entries]) async {
    final pending = [
      for (final entry in entries ?? _entries)
        if (entry.isSource && !entry._tagsRead) entry,
    ];
    if (pending.isEmpty) return;
    for (final entry in pending) {
      entry._cacheChecked = false;
    }
    await _takeCached(pending);
  }

  /// Stops using the tag cache after [error], reading files instead.
  void _dropTagCache(Object error) {
    final cache = tagCache;
    if (cache == null) return;
    Arcane.log(
      "Tag cache failed, reading files instead",
      metadata: {"error": "$error"},
      level: Level.warning,
      module: "Playlist",
    );
    tagCache = null;
    unawaited(cache.close().catchError((Object _) {}));
  }

  /// How many entries one station name lookup covers. The directory is
  /// asked one address at a time, so this only bounds one round.
  static const _nameBatchSize = 25;

  /// Entries whose title is still their stream address, still to be named,
  /// in order.
  final Queue<PlaylistEntry> _nameQueue = Queue();
  bool _readingNames = false;

  /// Queues the [entries] whose title is still their location — the stream
  /// addresses — to take the name of the station that plays there.
  void _queueStationNames(List<PlaylistEntry> entries) {
    if (stationNames == null) return;
    _nameQueue.addAll(
      entries.where(
        (entry) =>
            entry.isUrl &&
            !entry.isSource &&
            entry.title == PlaylistEntry._defaultTitle(entry.location),
      ),
    );
    if (!_readingNames) unawaited(_drainNameQueue());
  }

  Future<void> _drainNameQueue() async {
    _readingNames = true;
    // The names this drain has found, by url, so an address the queue holds
    // twice is asked once and both entries take the name.
    final resolved = <String, String>{};
    try {
      while (_nameQueue.isNotEmpty) {
        final batch = <PlaylistEntry>[];
        var changed = false;
        while (batch.length < _nameBatchSize && _nameQueue.isNotEmpty) {
          final entry = _nameQueue.removeFirst();
          if (entry.title != PlaylistEntry._defaultTitle(entry.location)) {
            continue; // Named meanwhile.
          }
          final name = resolved[entry.location];
          if (name != null) {
            entry.title = name;
            changed = true;
          } else {
            batch.add(entry);
          }
        }
        if (batch.isNotEmpty) {
          final names = stationNames;
          if (names == null) return;
          final Map<String, String> found;
          try {
            found = await names.namesFor([
              for (final entry in batch) entry.location,
            ]);
          } on Object catch (error) {
            Arcane.log(
              "Could not read the station names",
              metadata: {"error": "$error", "urls": batch.length},
              level: Level.warning,
              module: "Playlist",
            );
            // The batch goes back to the front, for a later add to try
            // again.
            for (final entry in batch.reversed) {
              _nameQueue.addFirst(entry);
            }
            return;
          }
          for (final entry in batch) {
            final name = found[entry.location];
            if (name == null || name.isEmpty) continue;
            resolved[entry.location] = name;
            if (entry.title == PlaylistEntry._defaultTitle(entry.location)) {
              entry.title = name;
              changed = true;
            }
          }
        }
        if (changed) notifyListeners();
      }
    } finally {
      _readingNames = false;
    }
  }

  /// Tag reads that have started but not yet been applied.
  final Set<Future<void>> _tagReads = {};

  /// Completes once [entry]'s tags have been read (or tried), reading them
  /// now when they are still waiting in the queue.
  Future<void> tagsRead(PlaylistEntry entry) {
    if (entry.isSource) return takeSourceTags([entry]);
    if (entry.isUrl) return Future.value();
    if (!entry._tagsRead) return _readTagsOf([entry]);
    return entry._tagsReading ?? Future.value();
  }

  /// Reads the tags of [entries], from the tag cache when it has them and
  /// otherwise from their files (in a background isolate), and applies them.
  /// With a [reread] other than [_Reread.none], the files are read whatever
  /// the cache holds, and the rows that changed are updated.
  Future<void> _readTagsOf(
    List<PlaylistEntry> entries, {
    _Reread reread = _Reread.none,
  }) {
    final read = _readAndApplyTags(entries, reread: reread);
    _tagReads.add(read);
    for (final entry in entries) {
      entry._tagsReading = read;
    }
    return read.whenComplete(() => _tagReads.remove(read));
  }

  Future<void> _readAndApplyTags(
    List<PlaylistEntry> entries, {
    required _Reread reread,
  }) async {
    final ids = Map<PlaylistEntry, int>.identity();
    for (final entry in entries) {
      entry._tagsRead = true;
      ids[entry] = ++entry._tagReadId;
    }
    // Whether no later read of [entry] has started since this one.
    bool latest(PlaylistEntry entry) => entry._tagReadId == ids[entry];
    var files = entries;
    if (reread == _Reread.none) {
      final rows = await _lookUp(entries);
      if (rows.isNotEmpty) {
        files = [];
        for (final entry in entries) {
          final row = rows[entry.location];
          if (row == null) {
            files.add(entry);
          } else if (latest(entry)) {
            _applyTags(entry, row);
          }
        }
        notifyListeners();
      }
    }
    if (files.isEmpty) return;
    final List<TrackTags?> tags;
    try {
      tags = await _readTagsInBackground([
        for (final entry in files) entry.location,
      ]);
    } on Object catch (error) {
      Arcane.log(
        "Tag reading failed",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "Playlist",
      );
      // Let a later read (or sort) try these again.
      for (final entry in files) {
        if (latest(entry)) entry._tagsRead = false;
      }
      return;
    }
    final read = tags.nonNulls.toList();
    final byPath = {for (final tag in read) tag.path: tag};
    for (final entry in files) {
      final tag = byPath[entry.location];
      if (tag == null || !latest(entry)) continue;
      final (title, duration) = (entry.title, entry.duration);
      _applyTags(entry, tag, reread: reread);
      if (reread != _Reread.none &&
          (entry.title != title || entry.duration != duration)) {
        _revision++;
      }
    }
    notifyListeners();
    await _storeTags(read, onlyChanged: reread != _Reread.none);
  }

  /// Adds [tags] to the tag cache; with [onlyChanged], only those that
  /// differ from their rows.
  Future<void> _storeTags(
    List<TrackTags> tags, {
    required bool onlyChanged,
  }) async {
    final cache = tagCache;
    if (cache == null || tags.isEmpty) return;
    try {
      var changed = tags;
      if (onlyChanged) {
        final rows = await cache.lookup([for (final tag in tags) tag.path]);
        changed = [
          for (final tag in tags)
            if (rows[tag.path] != tag) tag,
        ];
      }
      await cache.store(changed);
    } on Object catch (error) {
      _dropTagCache(error);
    }
  }

  /// Gives [entry] what [tags] say. The title becomes "Artist - Title"
  /// unless it came from the playlist file; the length, bitrate, sample
  /// rate and channels fill in what isn't known.
  ///
  /// When [reread], the title is rebuilt even when it came from the playlist
  /// file (back to the file name when the tags have none), and what the tags
  /// know replaces the rest; except that [_Reread.refresh] keeps a known length
  /// (the decoder's, which is more exact than the tags').
  static void _applyTags(
    PlaylistEntry entry,
    TrackTags tags, {
    _Reread reread = _Reread.none,
  }) {
    entry
      ..artist = tags.artist
      ..album = tags.album
      ..trackTitle = tags.title
      ..genres = tags.genres
      ..trackNumber = tags.trackNumber
      ..discNumber = tags.discNumber;
    if (reread != _Reread.none) {
      entry
        ..titleFromList = false
        ..title = PlaylistEntry._defaultTitle(entry.location)
        ..bitrate = tags.bitrate ?? entry.bitrate
        ..sampleRate = tags.sampleRate ?? entry.sampleRate
        ..channels = tags.channels ?? entry.channels;
      if (reread == _Reread.rebuild) {
        entry.duration = tags.duration ?? entry.duration;
      }
    }
    if (!entry.titleFromList && tags.title != null && tags.title!.isNotEmpty) {
      entry.title = tags.artist != null && tags.artist!.isNotEmpty
          ? "${tags.artist} - ${tags.title}"
          : tags.title!;
    }
    entry.duration ??= tags.duration;
    entry.bitrate ??= tags.bitrate;
    entry.sampleRate ??= tags.sampleRate;
    entry.channels ??= tags.channels;
  }

  /// Re-reads the tags of [entry], which has just started playing, from its
  /// file, so that a file tagged since it was cached shows its new tags;
  /// its cache row is updated if they changed.
  Future<void> refreshTags(PlaylistEntry entry) async {
    if (entry.isUrl) return;
    await _readTagsOf([entry], reread: _Reread.refresh);
  }

  /// Counts [refreshAllTags] runs, so that a newer one (or a new list)
  /// stops an older one.
  int _refreshRun = 0;

  /// Re-reads every file entry's tags from its file, in the background and
  /// a small batch at a time, so that tags changed since they were cached
  /// (by another program, or by an earlier run) show up; the entries and
  /// cache rows that changed are updated, and the rest are left alone. Run
  /// at startup, after the list is restored from the cache. First reads of
  /// new entries go first.
  Future<void> refreshAllTags() async {
    final run = ++_refreshRun;
    final entries = [
      for (final entry in _entries)
        if (!entry.isUrl) entry,
    ];
    for (var start = 0; start < entries.length; start += _tagBatchSize) {
      while (_readingTags && run == _refreshRun) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      if (run != _refreshRun) return;
      final batch = entries.sublist(
        start,
        min(start + _tagBatchSize, entries.length),
      );
      await _readTagsOf(batch, reread: _Reread.refresh);
    }
  }

  /// Re-reads the tags of the file at [path] after they were written (File
  /// info), updating its entries and its tag cache row.
  Future<void> fileTagsChanged(String path) async {
    if (path.contains("://")) return;
    final entries = [
      for (final entry in _entries)
        if (entry.location == path) entry,
    ];
    if (entries.isNotEmpty) {
      await _readTagsOf(entries, reread: _Reread.refresh);
      return;
    }
    // Not in the playlist: only its row (if any) needs to change.
    try {
      final tags = (await _readTagsInBackground([path])).nonNulls.toList();
      await _storeTags(tags, onlyChanged: true);
    } on Object catch (error) {
      Arcane.log(
        "Tag reading failed",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "Playlist",
      );
    }
  }

  /// Re-reads the tags of the selected file entries from their files,
  /// rebuilding their titles and updating the tag cache (MISC > Misc
  /// options > Rebuild titles on selection, `IDC_PLAYLIST_RESET_CACHE`).
  Future<void> rebuildSelectedTitles() => rebuildTitles(_selected);

  /// [rebuildSelectedTitles] for the entries at [indices].
  Future<void> rebuildTitles(Set<int> indices) async {
    final entries = [
      for (final i in indices.toList()..sort())
        if (i >= 0 && i < _entries.length && !_entries[i].isUrl) _entries[i],
    ];
    if (entries.isEmpty) return;
    for (var start = 0; start < entries.length; start += _tagBatchSize) {
      await _readTagsOf(
        entries.sublist(start, min(start + _tagBatchSize, entries.length)),
        reread: _Reread.rebuild,
      );
    }
  }

  /// Records what the decoder learned about [entry] (e.g. a length the tags
  /// did not have).
  void updateEntry(PlaylistEntry entry, {Duration? duration}) {
    if (duration != null && duration > Duration.zero) entry.duration = duration;
    notifyListeners();
  }

  /// Takes what a playing station reports for [entry]: what is on now
  /// ([title], its `StreamTitle`, "Artist - Title"), which becomes the
  /// entry's [PlaylistEntry.streamTitle] while the entry keeps its own
  /// title, and the [bitrate] (kbps) and [sampleRate] (Hz) it announces.
  /// Null values leave the entry as it is.
  void updateStreamEntry(
    PlaylistEntry entry, {
    String? title,
    int? bitrate,
    int? sampleRate,
  }) {
    var changed = false;
    if (title != null && title != entry.streamTitle) {
      entry.streamTitle = title;
      // The artist and title for the OS media session.
      final dash = title.indexOf(" - ");
      entry.artist = dash < 0 ? null : title.substring(0, dash);
      entry.trackTitle = dash < 0 ? title : title.substring(dash + 3);
      changed = true;
    }
    if (bitrate != null && bitrate != entry.bitrate) {
      entry.bitrate = bitrate;
      changed = true;
    }
    if (sampleRate != null && sampleRate != entry.sampleRate) {
      entry.sampleRate = sampleRate;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  /// Forgets what the station on [entry] was playing, once it stops.
  void clearStreamTitle(PlaylistEntry entry) {
    if (entry.streamTitle == null) return;
    entry
      ..streamTitle = null
      ..artist = null
      ..trackTitle = null;
    notifyListeners();
  }

  // --- Current entry and navigation ----------------------------------------

  void setCurrent(int index) {
    if (index < -1 || index >= _entries.length) return;
    _currentChosen = index >= 0;
    if (index == _current) return;
    _current = index;
    // Don't make the playing track wait its turn behind the rest of the list.
    final entry = currentEntry;
    if (entry != null && !entry.isUrl && !entry._tagsRead) {
      unawaited(_readTagsOf([entry]));
    }
    notifyListeners();
  }

  /// The entry after the current one: a random other entry in [shuffle]
  /// mode, wrapping around only with [repeat]. Returns -1 at the end.
  int nextIndex({required bool shuffle, required bool repeat}) {
    if (_entries.isEmpty) return -1;
    if (shuffle) return _randomOther();
    final next = _current + 1;
    if (next < _entries.length) return next;
    return repeat ? 0 : -1;
  }

  /// The entry before the current one (wrapping to the end).
  int previousIndex({required bool shuffle}) {
    if (_entries.isEmpty) return -1;
    if (shuffle) return _randomOther();
    return _current <= 0 ? _entries.length - 1 : _current - 1;
  }

  /// A random entry, any of them (the current one included), or -1 when the
  /// playlist is empty.
  int randomIndex() => _entries.isEmpty ? -1 : _random.nextInt(_entries.length);

  int _randomOther() {
    if (_entries.length == 1) return 0;
    var index = _current;
    while (index == _current) {
      index = _random.nextInt(_entries.length);
    }
    return index;
  }

  // --- Selection -------------------------------------------------------------

  @override
  void select(Set<int> indices) {
    _selected
      ..clear()
      ..addAll(indices.where((i) => i >= 0 && i < _entries.length));
    notifyListeners();
  }

  @override
  void selectAll() => select({for (var i = 0; i < _entries.length; i++) i});

  @override
  void selectNone() => select({});

  @override
  void invertSelection() => select({
    for (var i = 0; i < _entries.length; i++)
      if (!_selected.contains(i)) i,
  });

  // --- Removing ---------------------------------------------------------------

  /// Removes the entries at [indices], keeping the current entry current when
  /// it survives.
  void removeAt(Set<int> indices) {
    if (indices.isEmpty) return;
    final current = currentEntry;
    final kept = <PlaylistEntry>[];
    for (var i = 0; i < _entries.length; i++) {
      if (!indices.contains(i)) kept.add(_entries[i]);
    }
    _replaceEntries(kept, current: current);
  }

  @override
  void removeSelected() => removeAt(_selected);

  /// Keeps only the selected entries (REM > Crop).
  @override
  void crop() => removeAt({
    for (var i = 0; i < _entries.length; i++)
      if (!_selected.contains(i)) i,
  });

  @override
  void clear() {
    if (_entries.isNotEmpty) _revision++;
    _refreshRun++;
    _entries.clear();
    _selected.clear();
    _tagQueue.clear();
    _fileQueue.clear();
    _nameQueue.clear();
    _current = -1;
    _currentChosen = false;
    notifyListeners();
  }

  /// Removes entries whose file no longer exists.
  void removeDeadFiles() => removeAt({
    for (var i = 0; i < _entries.length; i++)
      if (!_entries[i].isUrl && !File(_entries[i].location).existsSync()) i,
  });

  /// Moves entry [from] to position [to], keeping the current entry current
  /// and the selected entries selected.
  void move(int from, int to) {
    final length = _entries.length;
    if (from == to || from < 0 || to < 0 || from >= length || to >= length) {
      return;
    }
    final current = currentEntry;
    final selected = [for (final i in _selected) _entries[i]];
    _entries.insert(to, _entries.removeAt(from));
    _selected
      ..clear()
      ..addAll(selected.map(_entries.indexOf));
    _current = current == null ? -1 : _entries.indexOf(current);
    _revision++;
    notifyListeners();
  }

  /// Moves the selected entries one place up ([delta] -1) or down (1)
  /// (Alt+Up/Down, `ID_PE_MOVEUP`/`DOWN`), keeping them selected.
  @override
  void moveSelection(int delta) {
    if (_selected.isEmpty) return;
    final sorted = _selected.toList()..sort();
    if (delta < 0 && sorted.first == 0) return;
    if (delta > 0 && sorted.last == _entries.length - 1) return;
    final current = currentEntry;
    final order = delta < 0 ? sorted : sorted.reversed;
    for (final i in order) {
      final entry = _entries.removeAt(i);
      _entries.insert(i + delta, entry);
    }
    _selected
      ..clear()
      ..addAll(sorted.map((i) => i + delta));
    _current = current == null ? -1 : _entries.indexOf(current);
    _revision++;
    notifyListeners();
  }

  /// Removes repeated locations, keeping the first of each.
  void removeDuplicates() {
    final seen = <String>{};
    removeAt({
      for (var i = 0; i < _entries.length; i++)
        if (!seen.add(_entries[i].location)) i,
    });
  }

  // --- Ordering ---------------------------------------------------------------

  /// Whether a [sort] is under way (reading tags or ordering entries).
  bool get sorting => _sortsRunning > 0;
  int _sortsRunning = 0;

  /// Counts [sort] calls, so only the latest one's order is applied.
  int _sortGeneration = 0;

  /// Sorts by [by] the way the classic player does: case-insensitively, with runs of
  /// digits compared as numbers ("Track 2" before "Track 10"). Title and file
  /// name sorts ignore a leading "The ", so "The Beatles" sorts as "Beatles".
  /// The path sort orders by folder, then by file name within a folder, with
  /// entries that have no folder (URLs) first.
  ///
  /// The artist and album sorts (not in the classic player) first read any tags not yet
  /// read; they also ignore a leading "The ", put entries without the tag
  /// last, and order an album by disc and track number. Ties keep their
  /// current order.
  ///
  /// Long lists are ordered in a background isolate, so the windows stay
  /// responsive; [sorting] is true meanwhile. Entries added while it runs go
  /// at the end, and entries removed stay removed. A sort started while
  /// another runs replaces it.
  Future<void> sort(PlaylistSort by) async {
    final generation = ++_sortGeneration;
    _sortsRunning++;
    if (_sortsRunning == 1) notifyListeners();
    try {
      if (by.usesTags) await _readAllTags();
      final snapshot = List.of(_entries);
      final keys = [for (final entry in snapshot) _sortKey(by, entry)];
      final order = keys.length < _isolateSortMin
          ? sortOrder(keys)
          : await Isolate.run(() => sortOrder(keys));
      if (generation != _sortGeneration) return; // A later sort replaced it.
      final present = Set<PlaylistEntry>.identity()..addAll(_entries);
      final sorted = Set<PlaylistEntry>.identity()..addAll(snapshot);
      _replaceEntries([
        for (final i in order)
          if (present.contains(snapshot[i])) snapshot[i],
        for (final entry in _entries)
          if (!sorted.contains(entry)) entry,
      ], current: currentEntry);
    } finally {
      _sortsRunning--;
      if (_sortsRunning == 0) notifyListeners();
    }
  }

  /// Below this many entries a sort is quicker done on the spot than in an
  /// isolate.
  static const _isolateSortMin = 2000;

  /// What [by] compares for [entry], as plain data that can cross isolates:
  /// components compared in turn by [sortOrder]. Strings are already
  /// lowercased; a null sorts after any value.
  static List<Object?> _sortKey(PlaylistSort by, PlaylistEntry entry) {
    String plain(String s) {
      final lower = s.trim().toLowerCase();
      return lower.startsWith("the ") ? lower.substring(4) : lower;
    }

    String? tag(String? s) => s == null || s.trim().isEmpty ? null : plain(s);
    return switch (by) {
      PlaylistSort.title => [plain(entry.title)],
      PlaylistSort.fileName => [plain(_fileName(entry))],
      PlaylistSort.path => [
        if (_folder(entry).isEmpty) 0 else 1,
        _folder(entry).toLowerCase(),
        _fileName(entry).toLowerCase(),
      ],
      PlaylistSort.artist => [tag(entry.artist)],
      PlaylistSort.album => [
        tag(entry.album),
        entry.discNumber,
        entry.trackNumber,
      ],
      PlaylistSort.artistAlbum => [
        tag(entry.artist),
        tag(entry.album),
        entry.discNumber,
        entry.trackNumber,
      ],
    };
  }

  /// The indices of [keys] in sorted order (see [_sortKey]); ties keep their
  /// order. Runs in an isolate for long lists, so it uses only its argument.
  @visibleForTesting
  static List<int> sortOrder(List<List<Object?>> keys) {
    int compareKeys(List<Object?> a, List<Object?> b) {
      for (var i = 0; i < a.length; i++) {
        final x = a[i], y = b[i];
        if (x == null || y == null) {
          if (x != y) return x == null ? 1 : -1;
          continue;
        }
        final order = x is String
            ? core.LogicalOrder.compareLowered(x, y as String)
            : (x as int).compareTo(y as int);
        if (order != 0) return order;
      }
      return 0;
    }

    return List.generate(keys.length, (i) => i)..sort((i, j) {
      final order = compareKeys(keys[i], keys[j]);
      return order != 0 ? order : i.compareTo(j);
    });
  }

  /// While a sort reads the tags it needs: how many of the files it lacked
  /// tags for have been read, out of how many; null otherwise.
  ({int done, int total})? get sortTagProgress => _sortTagProgress;
  ({int done, int total})? _sortTagProgress;

  /// Reads the tags of every file entry that hasn't had them read: first
  /// from the tag cache, then the rest from their files in chunks a few at a
  /// time (so titles fill in as it goes, and slow disks overlap); and waits
  /// for reads already under way.
  Future<void> _readAllTags() async {
    final unread = [
      for (final entry in await _takeCached([
        for (final entry in _entries)
          if (entry.hasTags && !entry._tagsRead) entry,
      ]))
        if (!entry.isSource) entry,
    ];
    if (unread.isNotEmpty) {
      var done = 0, next = 0;
      _sortTagProgress = (done: 0, total: unread.length);
      notifyListeners();
      Future<void> worker() async {
        while (next < unread.length) {
          final chunk = unread.sublist(
            next,
            next = min(next + _sortTagChunk, unread.length),
          );
          // Skip what the background reader got to meanwhile.
          final toRead = [
            for (final entry in chunk)
              if (!entry._tagsRead) entry,
          ];
          if (toRead.isNotEmpty) await _readTagsOf(toRead);
          done += chunk.length;
          _sortTagProgress = (done: done, total: unread.length);
          notifyListeners();
        }
      }

      try {
        await Future.wait([for (var i = 0; i < _sortTagReaders; i++) worker()]);
      } finally {
        _sortTagProgress = null;
      }
    }
    while (_tagReads.isNotEmpty) {
      await Future.wait(List.of(_tagReads));
    }
  }

  /// Files per tag read while sorting: small, so the progress count moves
  /// every few hundred milliseconds even on a slow network drive (a chunk
  /// reports only when all of it is done).
  static const _sortTagChunk = _tagBatchSize;

  /// How many chunks are read at once.
  static const _sortTagReaders = 4;

  static String _fileName(PlaylistEntry e) =>
      e.location.substring(_folderEnd(e) + 1);

  /// The folder part of a file entry's location, or "" for a URL.
  static String _folder(PlaylistEntry e) =>
      e.isUrl ? "" : e.location.substring(0, max(_folderEnd(e), 0));

  static int _folderEnd(PlaylistEntry e) =>
      e.location.lastIndexOf(Platform.pathSeparator);

  /// The classic player's "logical" string order: case-insensitive, with runs of digits
  /// compared by value, and a digit sorting before any other character.
  static int compareLogical(String a, String b) =>
      core.LogicalOrder.compare(a, b);

  void reverse() =>
      _replaceEntries(_entries.reversed.toList(), current: currentEntry);

  void randomize() => _replaceEntries(
    List.of(_entries)..shuffle(_random),
    current: currentEntry,
  );

  void _replaceEntries(List<PlaylistEntry> entries, {PlaylistEntry? current}) {
    _revision++;
    _entries
      ..clear()
      ..addAll(entries);
    _selected.clear();
    _current = current == null ? -1 : _entries.indexOf(current);
    if (_current < 0) {
      _currentChosen = false;
      if (_entries.isNotEmpty) _current = 0;
    }
    notifyListeners();
  }

  // --- Playlist files ---------------------------------------------------------

  /// The locations listed in the `.m3u`/`.m3u8`/`.pls` file at [path].
  static Future<List<String>> parseList(String path) async => [
    for (final item in await readList(path)) item.location,
  ];

  /// The entries of the playlist file at [path]; see [ListFiles.read].
  static Future<List<ListItem>> readList(
    String path, {
    String Function(String location)? resolve,
  }) => ListFiles.read(path, resolve: resolve);

  /// The entries listed in [text]; see [ListFiles.parse].
  static List<ListItem> parseListText(
    String text, {
    required bool isPls,
    String? folder,
    String Function(String location)? resolve,
  }) => ListFiles.parse(text, isPls: isPls, folder: folder, resolve: resolve);

  /// Writes the playlist to [path] in the format its extension names, as the
  /// original's Save playlist does: `.pls`, or `.m3u`/`.m3u8`, of which the
  /// latter starts with a byte-order mark. See [PlaylistFile.encode].
  ///
  /// Saves to one file run one after another, and each writes the entries as
  /// they are when its turn comes. Those to other files don't wait for it, as
  /// one on a network share that is gone may never end. An edit made while the
  /// file is written is not in it, and a save that fails leaves the old file
  /// as it was.
  FutureResult<void, AppError> save(String path) async {
    final file = _saveKey(path);
    final before = _pendingSaves[file];
    final done = Completer<void>();
    _pendingSaves[file] = done.future;
    if (before != null) await before;
    try {
      return await _save(path);
    } finally {
      // Another save to the file may wait for this one by now.
      if (identical(_pendingSaves[file], done.future)) {
        unawaited(_pendingSaves.remove(file));
      }
      done.complete();
    }
  }

  /// Done when every save asked for so far is, which may be never: see [save].
  Future<void> get pendingSaves async {
    await Future.wait(_pendingSaves.values);
  }

  /// The last save asked for of each file that has one under way, by
  /// [_saveKey].
  final Map<String, Future<void>> _pendingSaves = {};

  /// One key for the ways to write [path], whatever its case, since many file
  /// systems ignore that.
  static String _saveKey(String path) => p.canonicalize(path).toLowerCase();

  FutureResult<void, AppError> _save(String path) async {
    final extension = extensionOf(path);
    final text = PlaylistFile.encode(
      _entries,
      pls: extension == "pls",
      folder: File(path).parent.path,
      separator: Platform.pathSeparator,
    );
    return PlaylistFile.write(
      path,
      extension == "m3u8" ? "\uFEFF$text" : text,
    );
  }
}

/// The embedded cover art of the file at [path] (the front cover when
/// there are several pictures), read in a background isolate; `null` when it
/// has none.
Future<Uint8List?> readArtwork(String path) => Isolate.run(() {
  try {
    final pictures = readMetadata(File(path), getImage: true).pictures;
    if (pictures.isEmpty) return null;
    final front = pictures.where(
      (p) => p.pictureType == PictureType.coverFront,
    );
    return (front.isEmpty ? pictures.first : front.first).bytes;
  } on Object {
    return null;
  }
});

/// Why tags are read from files whatever the tag cache holds.
enum _Reread {
  /// They aren't: the cache is used when it has them.
  none,

  /// Rebuild titles on selection.
  rebuild,

  /// The entry started playing, or its file's tags were edited.
  refresh,
}

/// Reads the tags of [files] in a background isolate (null for a file that
/// can't be read). A top-level function so the isolate's closure captures
/// nothing but [files].
Future<List<TrackTags?>> _readTagsInBackground(List<String> files) =>
    readTagsInBackground(files);
