import "dart:async";
import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";

import "../cache/tag_cache.dart";
import "../files/media_files.dart";
import "../files/track_tag_reader.dart";

/// Reads the tags of files, null for one that can't be read.
typedef TagReader = Future<List<TrackTags?>> Function(List<String> files);

/// The tracks the user added to the Media Library, with their tags. Which
/// files are in the library, and their tags, live in the SQLite tag cache
/// (see [open]), so the library is there on the next start and a file is
/// read only once.
class MediaLibrary extends ArcaneService {
  MediaLibrary({TagReader? readTags, bool Function(String path)? accepts})
    : _readTags = readTags ?? _defaultReader,
      accepts = accepts ?? MediaFiles.isAudio;

  /// A library of the video files instead of the audio files.
  MediaLibrary.videos({TagReader? readTags})
    : this(readTags: readTags, accepts: MediaFiles.isVideo);

  /// Which files the library takes when files or folders are added, and
  /// which of the files of the shared store are its own when it opens.
  final bool Function(String path) accepts;

  static Future<List<TrackTags?>> _defaultReader(List<String> files) =>
      readTagsInBackground(files);

  /// How many files one tag read covers.
  static const _batchSize = 32;

  final TagReader _readTags;
  final Map<String, TrackTags> _tracks = {};
  List<TrackTags>? _sorted;
  List<String> _sortArticles = const [];
  TagCache? _cache;
  LibraryStore? _store;
  bool _scanning = false;
  int _scanned = 0;
  bool _cancelRequested = false;

  /// Counts the [fill]s, so that one that was abandoned can tell.
  int _fills = 0;
  bool _disposed = false;

  /// Every track, sorted by artist, album, disc, track number and title.
  List<TrackTags> get tracks =>
      _sorted ??= (_tracks.values.toList()
        ..sort((a, b) => compareTracks(a, b, _sortArticles)));

  bool get isEmpty => _tracks.isEmpty;

  /// The leading articles (lowercase, such as `the`) that sorting skips;
  /// empty when sorting takes names as they are. Names are never changed,
  /// only where they sort.
  List<String> get sortArticles => _sortArticles;

  set sortArticles(List<String> articles) {
    final normalized = [
      for (final a in articles)
        if (a.trim().isNotEmpty) a.trim().toLowerCase(),
    ];
    if (_sameList(normalized, _sortArticles)) return;
    _sortArticles = normalized;
    _sorted = null;
  }

  static bool _sameList(List<String> a, List<String> b) =>
      a.length == b.length &&
      [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((e) => e);

  /// [name] with a leading one of [articles] moved to the end, `The XX`
  /// as `XX, The`; the article keeps its capitalization. Other names, and
  /// a name that is only an article, are returned as they are.
  static String displayName(String name, List<String> articles) {
    final key = sortKey(name, articles);
    final trimmed = name.trim();
    if (key.length >= trimmed.length) return name;
    final article = trimmed.substring(0, trimmed.length - key.length).trim();
    final rest = trimmed.substring(article.length).trimLeft();
    return "$rest, $article";
  }

  /// The text [name] sorts by: lowercase, without a leading one of
  /// [articles] (`the xx` sorts as `xx`). A name that is only an article
  /// keeps it.
  static String sortKey(String? name, [List<String> articles = const []]) {
    final lower = (name ?? "").trim().toLowerCase();
    for (final article in articles) {
      if (lower.length > article.length &&
          lower.startsWith(article) &&
          RegExp(r"\s").hasMatch(lower[article.length])) {
        final rest = lower.substring(article.length).trimLeft();
        if (rest.isNotEmpty) return rest;
      }
    }
    return lower;
  }

  /// The tags of the track at [path], or null when it is not in the library.
  TrackTags? tagsOf(String path) => _tracks[path];

  /// Whether files are being added.
  bool get scanning => _scanning;

  /// How many files the running scan has added so far.
  int get scanned => _scanned;

  /// Stops the running scan after the batch it is on. What was added so far
  /// stays. Does nothing when no scan is running.
  void cancel() {
    if (_scanning) _cancelRequested = true;
  }

  /// Empties the library and lets go of a running [fill], whose tracks are no
  /// longer wanted: another can start at once. Only for a library whose tracks
  /// come from a server ([fill], [replaceWith]). A scan of files is not let go
  /// of but goes on adding ([cancel] stops it), and the store keeps its files.
  void abandon() {
    _fills++;
    _scanning = false;
    _cancelRequested = false;
    _scanned = 0;
    _tracks.clear();
    _sorted = null;
    if (!_disposed) notifyListeners();
  }

  /// How tracks are ordered in the library.
  static int compareTracks(
    TrackTags a,
    TrackTags b, [
    List<String> articles = const [],
  ]) {
    final byArtist = _compareText(a.artist, b.artist, articles);
    if (byArtist != 0) return byArtist;
    final byAlbum = _compareText(a.album, b.album, articles);
    if (byAlbum != 0) return byAlbum;
    final byDisc = (a.discNumber ?? 0).compareTo(b.discNumber ?? 0);
    if (byDisc != 0) return byDisc;
    final byNumber = (a.trackNumber ?? 0).compareTo(b.trackNumber ?? 0);
    if (byNumber != 0) return byNumber;
    final byTitle = _compareText(a.title, b.title, articles);
    return byTitle != 0 ? byTitle : a.path.compareTo(b.path);
  }

  static int _compareText(
    String? a,
    String? b,
    List<String> articles,
  ) => sortKey(a, articles).compareTo(sortKey(b, articles));

  /// The artists of the tracks, sorted; tracks without one count as
  /// `null` and are left out.
  List<String> get artists => artistsFor();

  /// The artists of the tracks, including collaborators when requested.
  /// [splitAmpersands] treats `&` as a separator too. [hideGuestOnly] leaves
  /// out the [guestOnlyArtists].
  List<String> artistsFor({
    bool parseCollaborators = false,
    bool splitAmpersands = false,
    bool hideGuestOnly = false,
  }) => _withoutGuests(
    _distinct(
      _artistNamesOf(
        tracks,
        parseCollaborators: parseCollaborators,
        splitAmpersands: splitAmpersands,
      ),
    ),
    hide: hideGuestOnly && parseCollaborators,
    splitAmpersands: splitAmpersands,
  );

  /// The lowercased names that are credited only after another artist, on
  /// every track that names them, when collaborators are parsed.
  Set<String> guestOnlyArtists({bool splitAmpersands = false}) {
    final leads = <String>{};
    final guests = <String>{};
    for (final track in tracks) {
      final names = artistNames(
        track.artist,
        parseCollaborators: true,
        splitAmpersands: splitAmpersands,
      );
      if (names.isEmpty) continue;
      leads.add(names.first.toLowerCase());
      guests.addAll(names.skip(1).map((name) => name.toLowerCase()));
    }
    return guests.difference(leads);
  }

  List<String> _withoutGuests(
    List<String> names, {
    required bool hide,
    required bool splitAmpersands,
  }) {
    if (!hide) return names;
    final guests = guestOnlyArtists(splitAmpersands: splitAmpersands);
    return [
      for (final name in names)
        if (!guests.contains(name.toLowerCase())) name,
    ];
  }

  Iterable<String> _artistNamesOf(
    Iterable<TrackTags> from, {
    required bool parseCollaborators,
    required bool splitAmpersands,
  }) => from.expand(
    (track) => artistNames(
      track.artist,
      parseCollaborators: parseCollaborators,
      splitAmpersands: splitAmpersands,
    ),
  );

  /// The label of the artist that [name] belongs to: names that differ only
  /// by capitalization are one artist, shown as the spelling of the most
  /// tracks. A tie goes to the spelling that sorts first by code units.
  /// Returns [name] when the library has no such artist.
  String artistLabel(
    String name, {
    bool parseCollaborators = false,
    bool splitAmpersands = false,
  }) {
    final key = name.toLowerCase();
    final counts = <String, int>{};
    for (final track in tracks) {
      for (final n in artistNames(
        track.artist,
        parseCollaborators: parseCollaborators,
        splitAmpersands: splitAmpersands,
      )) {
        if (n.toLowerCase() == key) counts[n] = (counts[n] ?? 0) + 1;
      }
    }
    return mostCommonSpelling(counts) ?? name;
  }

  /// The spelling with the highest count; a tie goes to the one that sorts
  /// first by code units. Null when [counts] is empty.
  static String? mostCommonSpelling(Map<String, int> counts) {
    String? best;
    for (final entry in counts.entries) {
      if (best == null ||
          entry.value > counts[best]! ||
          (entry.value == counts[best] && entry.key.compareTo(best) < 0)) {
        best = entry.key;
      }
    }
    return best;
  }

  /// The names in an artist tag. Collaborator names are split only when
  /// [parseCollaborators] is enabled; `&` is split only when
  /// [splitAmpersands] is also enabled.
  static List<String> artistNames(
    String? artist, {
    bool parseCollaborators = false,
    bool splitAmpersands = false,
  }) {
    if (artist == null || artist.trim().isEmpty) return const [];
    if (!parseCollaborators) return [artist];
    final names = <String>[];
    final separators = splitAmpersands
        ? _collaboratorSeparator
        : _collaboratorSeparatorWithoutAmpersand;
    for (final part in artist.split(separators)) {
      final name = part.trim();
      if (name.isNotEmpty &&
          !names.any(
            (existing) => existing.toLowerCase() == name.toLowerCase(),
          )) {
        names.add(name);
      }
    }
    return names;
  }

  static final _collaboratorSeparator = RegExp(
    r"\s*(?:,|;|&|\+|\bw\/|\/|•|"
    r"\b(?:feat(?:uring)?|ft)\b\.?|"
    r"\b(?:and|with|vs)\b\.?|"
    // A lone x, between spaces: "X-Men" and "Lil Nas X" keep theirs.
    r"(?<=\s)x(?=\s))\s*",
    caseSensitive: false,
  );

  static final _collaboratorSeparatorWithoutAmpersand = RegExp(
    r"\s*(?:,|;|\+|\bw\/|\/|•|"
    r"\b(?:feat(?:uring)?|ft)\b\.?|"
    r"\b(?:and|with|vs)\b\.?|"
    // A lone x, between spaces: "X-Men" and "Lil Nas X" keep theirs.
    r"(?<=\s)x(?=\s))\s*",
    caseSensitive: false,
  );

  /// Whether [track] is credited to [artist], including collaborators when
  /// [parseCollaborators] is enabled.
  static bool trackIsBy(
    TrackTags track,
    String artist, {
    bool parseCollaborators = false,
    bool splitAmpersands = false,
  }) => artistNames(
    track.artist,
    parseCollaborators: parseCollaborators,
    splitAmpersands: splitAmpersands,
  ).any((name) => name.toLowerCase() == artist.toLowerCase());

  /// The artists of the tracks that match [query] (see [search]), sorted.
  /// [hideGuestOnly] leaves out the [guestOnlyArtists].
  List<String> artistsMatching(
    String query, {
    bool parseCollaborators = false,
    bool splitAmpersands = false,
    bool hideGuestOnly = false,
  }) {
    final words = _words(query);
    return _withoutGuests(
      _distinct(
        _artistNamesOf(
          tracks.where((t) => _matches(t, words)),
          parseCollaborators: parseCollaborators,
          splitAmpersands: splitAmpersands,
        ),
      ),
      hide: hideGuestOnly && parseCollaborators,
      splitAmpersands: splitAmpersands,
    );
  }

  /// The albums of [artist]'s tracks (of all tracks when null) that match
  /// [query] (see [search]).
  List<String> albums({
    String? artist,
    String query = "",
    bool parseCollaborators = false,
    bool splitAmpersands = false,
  }) {
    final words = _words(query);
    return _distinct(
      tracks
          .where(
            (t) =>
                (artist == null ||
                    trackIsBy(
                      t,
                      artist,
                      parseCollaborators: parseCollaborators,
                      splitAmpersands: splitAmpersands,
                    )) &&
                _matches(t, words),
          )
          .map((t) => t.album),
    );
  }

  static List<String> _words(String query) => query
      .toLowerCase()
      .split(RegExp(r"\s+"))
      .where((w) => w.isNotEmpty)
      .toList();

  /// The distinct values, sorted. Values that differ only by capitalization
  /// are one value, labeled by its most common spelling (see [artistLabel]).
  List<String> _distinct(Iterable<String?> values) {
    final spellings = <String, Map<String, int>>{};
    for (final value in values) {
      if (value == null || value.trim().isEmpty) continue;
      final counts = spellings.putIfAbsent(value.toLowerCase(), () => {});
      counts[value] = (counts[value] ?? 0) + 1;
    }
    return [for (final counts in spellings.values) mostCommonSpelling(counts)!]
      ..sort((a, b) {
        final byKey = sortKey(a, _sortArticles).compareTo(
          sortKey(b, _sortArticles),
        );
        return byKey != 0 ? byKey : a.compareTo(b);
      });
  }

  /// The tracks of [artist] and [album] (any when null) whose artist, album,
  /// title or file name contains every word of [query].
  List<TrackTags> search({
    String query = "",
    String? artist,
    String? album,
    bool parseCollaborators = false,
    bool splitAmpersands = false,
  }) {
    final words = _words(query);
    return [
      for (final track in tracks)
        if ((artist == null ||
                trackIsBy(
                  track,
                  artist,
                  parseCollaborators: parseCollaborators,
                  splitAmpersands: splitAmpersands,
                )) &&
            (album == null ||
                track.album?.toLowerCase() == album.toLowerCase()) &&
            _matches(track, words))
          track,
    ];
  }

  static bool _matches(TrackTags track, List<String> words) {
    if (words.isEmpty) return true;
    final haystack = [
      track.artist,
      track.album,
      track.title,
      track.path.split(RegExp(r"[\\/]")).last,
    ].whereType<String>().join("\n").toLowerCase();
    return words.every(haystack.contains);
  }

  /// Adds the audio files of [locations]: files as they are, folders with
  /// everything in them. Files that are already in the library are skipped,
  /// and tags the cache has are not read from the files again.
  Future<void> add(Iterable<String> locations) async {
    if (_scanning) return;
    _scanning = true;
    _cancelRequested = false;
    _scanned = 0;
    notifyListeners();
    try {
      final files = <String>[];
      for (final location in locations) {
        files.addAll(await _expand(location));
      }
      // Files already in the library are skipped, and so are repeats.
      await _take(
        {
          for (final file in files)
            if (!_tracks.containsKey(file)) file,
        }.toList(),
      );
    } finally {
      _scanning = false;
      _cancelRequested = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Replaces the tracks with those [producer] hands to its `add` callback,
  /// for a source whose tracks come from a server rather than from files.
  /// Counts as scanning while it runs, and [cancel] stops it.
  Future<void> fill(
    Future<void> Function(
      void Function(List<TrackTags> tracks) add,
      bool Function() isCancelled,
    )
    producer,
  ) async {
    if (_scanning) return;
    _scanning = true;
    final run = ++_fills;
    bool abandoned() => run != _fills;
    _cancelRequested = false;
    _scanned = 0;
    _tracks.clear();
    _sorted = null;
    notifyListeners();
    // Listeners re-sort and rebuild on every notification, so while pages
    // arrive quickly they hear about them at most every 250 ms.
    Timer? pending;
    try {
      await producer((tracks) {
        if (_disposed || abandoned()) return;
        for (final track in tracks) {
          _tracks[track.path] = track;
        }
        _sorted = null;
        _scanned += tracks.length;
        pending ??= Timer(const Duration(milliseconds: 250), () {
          pending = null;
          if (!_disposed) notifyListeners();
        });
      }, () => _disposed || _cancelRequested || abandoned());
    } finally {
      pending?.cancel();
      if (!abandoned()) {
        _scanning = false;
        _cancelRequested = false;
        if (!_disposed) notifyListeners();
      }
    }
  }

  /// Replaces the tracks with [tracks] without touching the store: for a
  /// library that only mirrors others, such as "All videos".
  void replaceWith(Iterable<TrackTags> tracks) {
    if (_disposed) return;
    _tracks
      ..clear()
      ..addEntries([for (final track in tracks) MapEntry(track.path, track)]);
    _sorted = null;
    notifyListeners();
  }

  /// Replaces the tags of the track with the same path, for what a source
  /// knows only for now (such as how much of an episode was played); the
  /// store is not touched.
  void update(TrackTags tags) {
    if (_disposed || !_tracks.containsKey(tags.path)) return;
    _tracks[tags.path] = tags;
    _sorted = null;
    notifyListeners();
  }

  /// Puts [files] in the library, reading the tags the cache lacks.
  Future<void> _take(List<String> files) async {
    for (var start = 0; start < files.length; start += _batchSize) {
      if (_disposed || _cancelRequested) return;
      final batch = files.sublist(
        start,
        (start + _batchSize).clamp(0, files.length),
      );
      final tags = await _tagsOf(batch);
      for (final path in batch) {
        // A file that can't be read is still worth listing.
        _tracks[path] = tags[path] ?? TrackTags(path);
      }
      await _guarded(() async => _store?.addToLibrary(batch));
      _sorted = null;
      _scanned += batch.length;
      if (!_disposed) notifyListeners();
    }
  }

  /// The tags of [files]: from the cache, and from the files for the rest
  /// (which are then cached).
  Future<Map<String, TrackTags>> _tagsOf(List<String> files) async {
    final found = <String, TrackTags>{
      ...?await _guarded(() async => _cache?.lookup(files)),
    };
    final missing = [
      for (final file in files)
        if (!found.containsKey(file)) file,
    ];
    if (missing.isNotEmpty) {
      final read = await _readTags(missing);
      final fresh = read.nonNulls.toList();
      for (final tags in fresh) {
        found[tags.path] = tags;
      }
      await _guarded(() async => _cache?.store(fresh));
    }
    return found;
  }

  /// Runs [action] on the cache; a failure is logged and the library goes
  /// on in memory.
  Future<T?> _guarded<T>(Future<T?> Function() action) async {
    try {
      return await action();
    } on Object catch (error) {
      Arcane.log(
        "The library's database failed",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "MediaLibrary",
      );
      return null;
    }
  }

  Future<List<String>> _expand(String location) async {
    if (await FileSystemEntity.isDirectory(location)) {
      final files = <String>[];
      await _walk(Directory(location), files);
      files.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      return files;
    }
    return accepts(location) ? [location] : const [];
  }

  /// Collects the audio files under [directory] into [files].
  ///
  /// Apple Music's library bundle (`Music Library.musiclibrary`) sits in
  /// ~/Music; macOS asks for "media library" access whenever a process
  /// reads inside it, and asks again on every launch. It holds no audio we
  /// can use, so it is not entered.
  Future<void> _walk(Directory directory, List<String> files) async {
    try {
      await for (final entity in directory.list()) {
        if (entity is Directory) {
          if (!_isProtectedBundle(entity.path)) await _walk(entity, files);
        } else if (entity is File && accepts(entity.path)) {
          files.add(entity.path);
        }
      }
    } on FileSystemException catch (error) {
      Arcane.log(
        "Could not scan the folder",
        metadata: {"path": directory.path, "error": "$error"},
        level: Level.warning,
        module: "MediaLibrary",
      );
    }
  }

  static bool _isProtectedBundle(String path) {
    final name = path.split("/").last.toLowerCase();
    return name.endsWith(".musiclibrary") ||
        name.endsWith(".photoslibrary") ||
        name.endsWith(".tvlibrary");
  }

  /// Reads the tags of those of [paths] that are in the library again,
  /// after they were edited.
  Future<void> refresh(Iterable<String> paths) async {
    final known = [
      for (final path in paths)
        if (_tracks.containsKey(path)) path,
    ];
    if (known.isEmpty) return;
    final read = (await _readTags(known)).nonNulls.toList();
    if (_disposed) return;
    for (final tags in read) {
      _tracks[tags.path] = tags;
    }
    _sorted = null;
    notifyListeners();
    await _guarded(() async => _cache?.store(read));
  }

  /// Removes the tracks at [paths] from the library (the files stay).
  Future<void> remove(Iterable<String> paths) async {
    final removed = paths.toList();
    removed.forEach(_tracks.remove);
    _sorted = null;
    notifyListeners();
    await _guarded(() async => _store?.removeFromLibrary(removed));
  }

  /// Empties the library.
  Future<void> clear() => remove(_tracks.keys.toList());

  /// Keeps the library in [cache] (when it is a [LibraryStore], as the
  /// SQLite one is) and loads what it holds. Files whose tags the cache
  /// lost are read again.
  Future<void> open(TagCache cache) async {
    _cache = cache;
    _store = cache is LibraryStore ? cache as LibraryStore : null;
    final stored = await _guarded(() async => _store?.libraryPaths());
    final paths = stored?.where(accepts).toList();
    if (paths == null || paths.isEmpty || _disposed) return;
    _scanning = true;
    _cancelRequested = false;
    _scanned = 0;
    notifyListeners();
    try {
      await _take(paths);
    } finally {
      _scanning = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
