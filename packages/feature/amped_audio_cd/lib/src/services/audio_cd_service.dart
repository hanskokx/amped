import "dart:async";
import "dart:io";
import "dart:typed_data";

import "package:amped_core/amped_core.dart";
import "package:amped_disc/amped_disc.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:crypto/crypto.dart";
import "package:material_ui/material_ui.dart";
import "package:path/path.dart" as p;

import "../api/disc_lookup_api.dart";
import "../classes/audio_disc.dart";
import "../classes/disc_metadata.dart";
import "../generated/audio_cd_localizations.dart";

/// Audio CDs as a source of the Media Library: a disc that is put in the
/// drive is a source with its tracks, named by MusicBrainz when it knows the
/// disc and by the disc itself or by number when it does not, with its cover.
/// Its tracks play from the disc: a track is read into a WAV file the first
/// time it plays.
class AudioCdService extends ArcaneService {
  AudioCdService({
    required this.monitor,
    required this.reader,
    required this.lookup,
    required this.cacheFolder,
    required this.strings,
    this.onTracks,
  }) {
    monitor.addListener(_sync);
    _sync();
  }

  /// What the source id of a disc starts with.
  static const sourcePrefix = "disc-";

  /// The id of the section of the library that holds the discs.
  static const sectionId = "discs";

  /// What the system calls a disc that has no title of its own.
  static const _genericVolumeName = "Audio CD";

  final DiscMonitor monitor;
  final DiscAudioReader reader;
  final DiscLookupApi lookup;

  /// Where tracks are read to while they play; emptied with the disc.
  final Directory cacheFolder;

  /// The words in the user's language.
  final AudioCdLocalizations Function() strings;

  /// Told about the tracks of a disc whenever they change, so the player can
  /// show their tags.
  final void Function(List<TrackTags> tracks)? onTracks;

  final Map<String, _Entry> _entries = {};
  final Map<String, Future<String>> _converting = {};
  bool _disposed = false;

  /// The discs in the drives, in the order they were put in.
  List<AudioDisc> get discs => [
    for (final entry in _entries.values) entry.view,
  ];

  /// The disc whose source is [sourceId], or null.
  AudioDisc? discOf(String sourceId) => _entries[sourceId]?.view;

  /// What the source id of the disc at [mountPath] is: the same every time
  /// the disc is put in.
  static String sourceIdOf(AudioToc toc) {
    final digest = sha1.convert(toc.musicBrainzDiscId.codeUnits);
    return "$sourcePrefix${digest.toString().substring(0, 16)}";
  }

  /// The location of track [number] of the disc [sourceId].
  static String locationOf(String sourceId, int number) =>
      SourceLocation.build(sourceId, "$number");

  /// Whether [location] is a track of a disc.
  bool owns(String location) {
    final parsed = SourceLocation.parse(location);
    return parsed != null && parsed.sourceId.startsWith(sourcePrefix);
  }

  void _sync() {
    if (_disposed) return;
    final present = <String, InsertedDisc>{
      for (final disc in monitor.value)
        if (disc.audio != null) sourceIdOf(disc.audio!): disc,
    };
    var changed = false;
    for (final id in _entries.keys.toList()) {
      if (present.containsKey(id)) continue;
      _entries.remove(id)!.library.dispose();
      _forget(id);
      changed = true;
    }
    for (final MapEntry(:key, :value) in present.entries) {
      if (_entries.containsKey(key)) continue;
      final entry = _Entry(key, value, _fallback(value));
      _entries[key] = entry;
      _publish(entry);
      unawaited(_lookUp(entry));
      changed = true;
    }
    if (changed) notifyListeners();
  }

  /// What the disc itself says: its title as the system reports it (CD-TEXT
  /// shows up as the volume's name), and nothing of its tracks.
  DiscMetadata _fallback(InsertedDisc disc) {
    final name = disc.volumeName.trim();
    final titled = name.isNotEmpty && name != _genericVolumeName;
    return DiscMetadata(
      source: titled ? DiscMetadataSource.volumeName : DiscMetadataSource.none,
      album: titled ? name : null,
    );
  }

  Future<void> _lookUp(_Entry entry) async {
    final result = await lookup.lookUp(entry.disc.audio!);
    if (_disposed || _entries[entry.id] != entry) return;
    final found = result.isSuccess ? result.value : null;
    if (found == null) return;
    entry.metadata = found;
    _publish(entry);
    notifyListeners();
    final release = found.releaseId;
    if (release == null) return;
    final cover = await lookup.cover(release);
    if (_disposed || _entries[entry.id] != entry) return;
    if (cover.isSuccess && cover.value != null) {
      entry.cover = cover.value;
      notifyListeners();
    }
  }

  void _publish(_Entry entry) {
    final tracks = tracksOf(entry.view);
    entry.library.replaceWith(tracks);
    onTracks?.call(tracks);
  }

  /// The tags of the tracks of [disc], named with what is known, then by
  /// number.
  List<TrackTags> tracksOf(AudioDisc disc) {
    final l10n = strings();
    final metadata = disc.metadata;
    return [
      for (final number in disc.trackNumbers)
        TrackTags(
          locationOf(disc.sourceId, number),
          artist: metadata.track(number)?.artist ?? metadata.artist,
          album: metadata.album ?? l10n.discTitle,
          title: metadata.track(number)?.title ?? l10n.discTrack(number),
          trackNumber: number,
          year: metadata.year,
          duration: disc.toc.lengthOf(number),
          bitrate: 1411,
          sampleRate: cdSampleRate,
          channels: cdChannels,
        ),
    ];
  }

  /// How the disc's source is called: the album, with its artist.
  String labelOf(AudioDisc disc) {
    final album = disc.metadata.album;
    final artist = disc.metadata.artist;
    if (album == null) return strings().discTitle;
    return artist == null ? album : "$artist – $album";
  }

  /// The section of the library with the discs, or null with none in the
  /// drives. [onRip] is asked for when the user wants a disc ripped.
  LibrarySourceSection? section({required void Function(AudioDisc) onRip}) {
    if (_entries.isEmpty) return null;
    final l10n = strings();
    return LibrarySourceSection(
      id: sectionId,
      kind: LibrarySourceKind.discs,
      sources: [
        for (final entry in _entries.values)
          LibrarySource(
            id: entry.id,
            label: labelOf(entry.view),
            library: entry.library,
            icon: Icons.album,
            emptyMessage: l10n.discEmpty,
          ),
      ],
      actions: [
        for (final entry in _entries.values)
          LibrarySectionAction(
            l10n.ripRow(labelOf(entry.view)),
            () => onRip(entry.view),
            icon: Icons.file_download_outlined,
            shortLabel: l10n.ripShort,
          ),
      ],
    );
  }

  /// A file the audio engine can play for the disc track at [location]: the
  /// track as WAV, read from the disc when it is first asked for. Throws
  /// when the disc is gone or cannot be read.
  Future<String> resolve(String location) {
    final parsed = SourceLocation.parse(location);
    final number = int.tryParse(parsed?.itemId ?? "");
    final entry = parsed == null ? null : _entries[parsed.sourceId];
    if (parsed == null || number == null || entry == null) {
      return Future.error(
        DiscReadException("The disc of $location is not in the drive"),
      );
    }
    return _converting[location] ??= _convert(entry, number).whenComplete(() {
      // A block: the future that remove returns would be waited for.
      _converting.remove(location);
    });
  }

  Future<String> _convert(_Entry entry, int number) async {
    final target = File(p.join(cacheFolder.path, entry.id, "$number.wav"));
    if (await target.exists()) return target.path;
    await target.parent.create(recursive: true);
    final part = File("${target.path}.part");
    final pcm = await reader.open(entry.disc, number);
    final sink = part.openWrite()..add(cdWavHeader(pcm.dataLength));
    try {
      await for (final chunk in pcm.readPcm()) {
        sink.add(chunk);
      }
      await sink.close();
    } on Object {
      await sink.close().catchError((Object _) {});
      await part.delete().catchError((Object _) => part);
      rethrow;
    }
    await part.rename(target.path);
    return target.path;
  }

  /// The cover of the disc that [location] is a track of, or null.
  Future<Uint8List?> artwork(String location) async {
    final parsed = SourceLocation.parse(location);
    return parsed == null ? null : _entries[parsed.sourceId]?.cover;
  }

  void _forget(String id) {
    final folder = Directory(p.join(cacheFolder.path, id));
    unawaited(
      folder.delete(recursive: true).then<void>((_) {}).catchError((
        Object error,
      ) {
        Arcane.log(
          "Could not remove the tracks read from the disc",
          level: Level.warning,
          module: "AudioCdService",
          metadata: {"error": "$error"},
        );
      }),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    monitor.removeListener(_sync);
    for (final id in _entries.keys) {
      _forget(id);
    }
    for (final entry in _entries.values) {
      entry.library.dispose();
    }
    _entries.clear();
    super.dispose();
  }
}

class _Entry {
  _Entry(this.id, this.disc, this.metadata);

  final String id;
  final InsertedDisc disc;
  final MediaLibrary library = MediaLibrary();
  DiscMetadata metadata;
  Uint8List? cover;

  AudioDisc get view => AudioDisc(
    disc: disc,
    sourceId: id,
    metadata: metadata,
    cover: cover,
  );
}
