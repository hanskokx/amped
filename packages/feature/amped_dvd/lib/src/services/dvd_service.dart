import "dart:async";
import "dart:convert";
import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_disc/amped_disc.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";

import "../api/movie_lookup_api.dart";
import "../classes/dvd_disc.dart";
import "../classes/movie_match.dart";
import "../generated/dvd_localizations.dart";
import "../store/dvd_choice_store.dart";

/// Why a title of a disc cannot be played.
class DvdUnplayableException implements Exception {
  const DvdUnplayableException(this.message);

  final String message;

  @override
  String toString() => "DvdUnplayableException: $message";
}

/// Video DVDs as a source of the Media Library: a disc put in the drive is a
/// source whose tracks are its titles, named by the film a search finds for
/// its volume label, with the poster as its cover. A title plays straight
/// from the disc's video files, with no menus; a disc whose video is
/// scrambled is shown but never played, because Amped does not decrypt.
class DvdService extends ArcaneService {
  DvdService({
    required this.monitor,
    required this.lookup,
    required this.store,
    required this.strings,
    this.onTracks,
    this.onUnplayable,
  }) {
    monitor.addListener(_sync);
    _sync();
  }

  /// What the source id of a disc starts with.
  static const sourcePrefix = "dvd-";

  /// The shortest title that is listed; shorter ones are menu clips.
  static const shortestTitle = Duration(seconds: 10);

  final ValueListenable<List<InsertedDisc>> monitor;
  final MovieLookupApi lookup;
  final DvdChoiceStore store;

  /// The words in the user's language.
  final DvdLocalizations Function() strings;

  /// Told about the tracks of a disc whenever they change, so the player can
  /// show their tags.
  final void Function(List<TrackTags> tracks)? onTracks;

  /// Told, with the words for the user, when playing a disc was refused.
  final void Function(DvdDisc disc, String title, String body)? onUnplayable;

  final Map<String, _Entry> _entries = {};
  bool _disposed = false;

  /// The discs in the drives, in the order they were put in.
  List<DvdDisc> get discs => [for (final entry in _entries.values) entry.view];

  /// The disc whose source is [sourceId], or null.
  DvdDisc? discOf(String sourceId) => _entries[sourceId]?.view;

  /// What the source id of [dvd] is: the same every time the disc is put in.
  static String sourceIdOf(VideoDvd dvd) => "$sourcePrefix${dvd.id}";

  /// The location of title [number] of the disc [sourceId]. The `.mpg` tells
  /// the player it is video.
  static String locationOf(String sourceId, int number) =>
      SourceLocation.build(sourceId, "$number.mpg");

  /// Whether [location] is a title of a DVD.
  bool owns(String location) {
    final parsed = SourceLocation.parse(location);
    return parsed != null && parsed.sourceId.startsWith(sourcePrefix);
  }

  void _sync() {
    if (_disposed) return;
    final present = <String, InsertedDisc>{
      for (final disc in monitor.value)
        if (disc.video != null) sourceIdOf(disc.video!): disc,
    };
    var changed = false;
    for (final id in _entries.keys.toList()) {
      if (present.containsKey(id)) continue;
      _entries.remove(id)!.library.dispose();
      changed = true;
    }
    for (final MapEntry(:key, :value) in present.entries) {
      if (_entries.containsKey(key)) continue;
      final entry = _Entry(key, value);
      _entries[key] = entry;
      _publish(entry);
      unawaited(_identify(entry));
      changed = true;
    }
    if (changed) notifyListeners();
  }

  /// What was kept of the disc is shown at once; the network is asked only
  /// for a disc that nothing is kept for.
  Future<void> _identify(_Entry entry) async {
    final kept = store.load(entry.dvd.id);
    if (kept != null) {
      entry
        ..film = kept.film
        ..known = kept.byUser ? DvdFilmKnown.chosen : DvdFilmKnown.found;
      _changed(entry);
      await _fetchCover(entry);
      return;
    }
    await _lookUp(entry);
  }

  /// Searches for the film the volume label names. A film is taken only when
  /// it is the one match of that title.
  Future<void> _lookUp(_Entry entry) async {
    final query = titleFromLabel(entry.disc.volumeName);
    if (query == null) return;
    final result = await lookup.search(query);
    if (_gone(entry)) return;
    if (!result.isSuccess) {
      Arcane.log(
        "Could not look the film up",
        level: Level.warning,
        module: "DvdService",
        metadata: {"error": "${result.error.message}"},
      );
      return;
    }
    final matches = result.value;
    final sure = confidentMatch(query, matches);
    entry.candidates = matches;
    if (sure != null) {
      entry
        ..film = sure
        ..known = DvdFilmKnown.found;
      await store.save(entry.dvd.id, DvdChoice(film: sure, byUser: false));
    }
    _changed(entry);
    await _fetchCover(entry);
  }

  Future<void> _fetchCover(_Entry entry) async {
    final url = entry.film?.thumbnail;
    if (url == null || entry.cover != null) return;
    final fetched = await lookup.picture(url);
    if (_gone(entry)) return;
    if (fetched.isSuccess && fetched.value != null) {
      entry.cover = fetched.value;
      notifyListeners();
    }
  }

  bool _gone(_Entry entry) => _disposed || _entries[entry.id] != entry;

  void _changed(_Entry entry) {
    _publish(entry);
    notifyListeners();
  }

  /// Searches again for the film of [disc], forgetting what was kept.
  Future<void> lookUpAgain(DvdDisc disc) async {
    final entry = _entries[disc.sourceId];
    if (entry == null) return;
    await store.forget(entry.dvd.id);
    entry
      ..film = null
      ..cover = null
      ..candidates = const []
      ..known = DvdFilmKnown.no;
    _changed(entry);
    await _lookUp(entry);
  }

  /// Searches for films by [query], for the user to choose from.
  Future<Result<List<MovieMatch>, AppError>> search(String query) =>
      lookup.search(query);

  /// Takes [film] as what [disc] holds, and keeps it.
  Future<void> choose(DvdDisc disc, MovieMatch film) async {
    final entry = _entries[disc.sourceId];
    if (entry == null) return;
    entry
      ..film = film
      ..cover = null
      ..known = DvdFilmKnown.chosen;
    _changed(entry);
    await store.save(entry.dvd.id, DvdChoice(film: film, byUser: true));
    await _fetchCover(entry);
  }

  /// Names [disc] with [title], which is no film Amped knows, and keeps it.
  Future<void> rename(DvdDisc disc, String title) =>
      choose(disc, MovieMatch(title: title.trim()));

  void _publish(_Entry entry) {
    final tracks = tracksOf(entry.view);
    entry.library.replaceWith(tracks);
    onTracks?.call(tracks);
  }

  /// The tags of the titles of [disc]: the main one carries the film's name,
  /// the others are numbered.
  List<TrackTags> tracksOf(DvdDisc disc) {
    final l10n = strings();
    final main = disc.dvd.mainTitle;
    return [
      for (final title in disc.dvd.titles)
        if (title.duration >= shortestTitle)
          TrackTags(
            locationOf(disc.sourceId, title.number),
            album: disc.title,
            title: title == main
                ? disc.title
                : l10n.dvdTitleNumber(title.number),
            trackNumber: title.number,
            year: disc.film?.year,
            duration: title.duration,
            description: disc.film?.summary,
          ),
    ];
  }

  /// How the disc's source is called: the film, with its year.
  String labelOf(DvdDisc disc) {
    final year = disc.film?.year;
    return year == null ? disc.title : strings().dvdFilmYear(disc.title, year);
  }

  /// The section of the library with the discs, or null with none in the
  /// drives.
  LibrarySourceSection? section() {
    if (_entries.isEmpty) return null;
    final l10n = strings();
    return LibrarySourceSection(
      id: "discs",
      kind: LibrarySourceKind.discs,
      sources: [
        for (final entry in _entries.values)
          LibrarySource(
            id: entry.id,
            label: labelOf(entry.view),
            library: entry.library,
            icon: Icons.album,
            hasMenu: true,
            movies: true,
            work: entry.view.protected
                ? SourceWork(label: l10n.dvdProtectedMark)
                : null,
            emptyMessage: l10n.dvdEmpty,
          ),
      ],
    );
  }

  /// What the player opens for the title at [location]: its video files
  /// joined as one (mpv's `edl://`). Throws a [DvdUnplayableException] when
  /// the disc is gone or its video is scrambled.
  Future<String> resolve(String location) async {
    final parsed = SourceLocation.parse(location);
    final number = int.tryParse(
      (parsed?.itemId ?? "").split(".").first,
    );
    final entry = parsed == null ? null : _entries[parsed.sourceId];
    final title = number == null ? null : entry?.dvd.title(number);
    final l10n = strings();
    if (entry == null || title == null) {
      throw DvdUnplayableException(l10n.dvdGoneBody);
    }
    if (title.encrypted) {
      onUnplayable?.call(
        entry.view,
        l10n.dvdProtectedTitle(entry.view.title),
        l10n.dvdProtectedBody,
      );
      throw DvdUnplayableException(l10n.dvdProtectedBody);
    }
    if (!await File(title.vobs.first).exists()) {
      throw DvdUnplayableException(l10n.dvdGoneBody);
    }
    return edlOf(title.vobs);
  }

  /// The poster of the disc that [location] is a title of, or null.
  Future<Uint8List?> artwork(String location) async {
    final parsed = SourceLocation.parse(location);
    return parsed == null ? null : _entries[parsed.sourceId]?.cover;
  }

  /// An mpv edit decision list that plays [files] one after the other. Each
  /// name carries its length in bytes, so no character in a path needs
  /// escaping.
  static String edlOf(List<String> files) =>
      "edl://${[
        for (final file in files) "%${utf8.encode(file).length}%$file",
      ].join(";")}";

  @override
  void dispose() {
    _disposed = true;
    monitor.removeListener(_sync);
    for (final entry in _entries.values) {
      entry.library.dispose();
    }
    _entries.clear();
    super.dispose();
  }
}

class _Entry {
  _Entry(this.id, this.disc);

  final String id;
  final InsertedDisc disc;
  final MediaLibrary library = MediaLibrary();

  MovieMatch? film;
  DvdFilmKnown known = DvdFilmKnown.no;
  List<MovieMatch> candidates = const [];
  Uint8List? cover;

  VideoDvd get dvd => disc.video!;

  DvdDisc get view => DvdDisc(
    disc: disc,
    sourceId: id,
    title: film?.title ?? titleFromLabel(disc.volumeName) ?? disc.volumeName,
    known: known,
    film: film,
    cover: cover,
    candidates: candidates,
  );
}
