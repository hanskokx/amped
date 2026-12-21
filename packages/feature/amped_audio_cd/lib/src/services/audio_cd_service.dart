import "dart:async";
import "dart:io";
import "dart:math";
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
import "../bloc/rip_bloc.dart";
import "../classes/audio_disc.dart";
import "../classes/disc_edits.dart";
import "../classes/disc_metadata.dart";
import "../generated/audio_cd_localizations.dart";
import "../rip/rip_step.dart";
import "../store/disc_metadata_store.dart";

/// Audio CDs as a source of the Media Library: a disc that is put in the
/// drive is a source with its tracks, named by MusicBrainz when it knows the
/// disc and by the disc itself or by number when it does not, with its cover.
/// Its tracks play from the disc: a track is read into a WAV file the first
/// time it plays, and starts playing while it is still being read.
class AudioCdService extends ArcaneService {
  AudioCdService({
    required this.monitor,
    required this.reader,
    required this.lookup,
    required this.cacheFolder,
    required this.strings,
    this.primeBytes = defaultPrimeBytes,
    DiscMetadataStore? store,
    this.onTracks,
  }) : store = store ?? MemoryDiscMetadataStore() {
    monitor.addListener(_sync);
    _sync();
  }

  /// What the source id of a disc starts with.
  static const sourcePrefix = "disc-";

  /// The id of the section of the library that holds the discs.
  static const sectionId = "discs";

  /// How much of a track is read before it starts to play: half a second.
  static const defaultPrimeBytes = cdSampleRate * 4 ~/ 2;

  /// What the system calls a disc that has no title of its own.
  static const _genericVolumeName = "Audio CD";

  final DiscMonitor monitor;
  final DiscAudioReader reader;
  final DiscLookupApi lookup;

  /// Where tracks are read to while they play; emptied with the disc.
  final Directory cacheFolder;

  /// How many bytes of a track are read before [resolve] returns.
  final int primeBytes;

  /// Where what is known of a disc is kept for the next time it is put in.
  final DiscMetadataStore store;

  /// The words in the user's language.
  final AudioCdLocalizations Function() strings;

  /// Told about the tracks of a disc whenever they change, so the player can
  /// show their tags.
  final void Function(List<TrackTags> tracks)? onTracks;

  final Map<String, _Entry> _entries = {};
  final Map<String, _TrackRead> _reads = {};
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
      unawaited(_restoreThenLookUp(entry));
      changed = true;
    }
    if (changed) notifyListeners();
  }

  /// What the disc itself says: its CD-TEXT where the system gives it, else its
  /// title as the system reports it for the volume, and nothing of its tracks.
  DiscMetadata _fallback(InsertedDisc disc) {
    final text = disc.text;
    if (text != null && !text.isEmpty) {
      return DiscMetadata(
        source: DiscMetadataSource.cdText,
        album: text.album,
        artist: text.artist,
        tracks: [
          for (final MapEntry(:key, :value) in text.tracks.entries)
            DiscTrackInfo(
              number: key,
              title: value.title,
              artist: value.artist,
            ),
        ],
      );
    }
    final name = disc.volumeName.trim();
    final titled = name.isNotEmpty && name != _genericVolumeName;
    return DiscMetadata(
      source: titled ? DiscMetadataSource.volumeName : DiscMetadataSource.none,
      album: titled ? name : null,
    );
  }

  /// What was kept of the disc the last time it was in the drive is shown at
  /// once; the network is asked only for a disc that nothing is kept for.
  Future<void> _restoreThenLookUp(_Entry entry) async {
    final stored = await store.load(entry.toc.musicBrainzDiscId);
    if (_disposed || _entries[entry.id] != entry) return;
    if (stored != null) {
      entry
        ..edits = stored.edits
        ..cover = stored.cover;
      if (stored.found != null) entry.found = stored.found!;
      _publish(entry);
      notifyListeners();
      if (stored.found != null) return;
    }
    await _lookUp(entry);
  }

  /// Asks MusicBrainz for the disc, and keeps the answer. Returns whether it
  /// knew the disc.
  Future<bool> _lookUp(_Entry entry) async {
    final result = await lookup.lookUp(entry.toc);
    if (_disposed || _entries[entry.id] != entry) return false;
    final found = result.isSuccess ? result.value : null;
    if (found == null) return false;
    entry.found = found;
    _publish(entry);
    notifyListeners();
    Uint8List? cover;
    final release = found.releaseId;
    if (release != null) {
      final fetched = await lookup.cover(release);
      if (_disposed || _entries[entry.id] != entry) return true;
      if (fetched.isSuccess && fetched.value != null) {
        cover = fetched.value;
        entry.cover = cover;
        notifyListeners();
      }
    }
    await store.saveFound(entry.toc.musicBrainzDiscId, found, cover: cover);
    return true;
  }

  /// Asks MusicBrainz for [disc] again, as the user asked. What they set by
  /// hand stays over what is found. Returns whether MusicBrainz knew the
  /// disc.
  Future<bool> fetchMetadata(AudioDisc disc) {
    final entry = _entries[disc.sourceId];
    return entry == null ? Future.value(false) : _lookUp(entry);
  }

  /// Lays [changes] over what the user set before, keeps them, and shows
  /// them. A field that [changes] leaves null is left as it was.
  Future<void> editMetadata(AudioDisc disc, DiscEdits changes) async {
    final entry = _entries[disc.sourceId];
    if (entry == null) return;
    entry.edits = entry.edits.merge(changes);
    _publish(entry);
    notifyListeners();
    await store.saveEdits(entry.toc.musicBrainzDiscId, entry.edits);
  }

  /// The disc that all of [locations] are tracks of, with their track numbers,
  /// or null when any is not a track of a disc in the drive or they are of more
  /// than one disc.
  ({AudioDisc disc, Set<int> tracks})? selectionOf(List<String> locations) {
    if (locations.isEmpty) return null;
    String? sourceId;
    final numbers = <int>{};
    for (final location in locations) {
      final parsed = SourceLocation.parse(location);
      final number = int.tryParse(parsed?.itemId ?? "");
      if (parsed == null || number == null) return null;
      if (sourceId != null && sourceId != parsed.sourceId) return null;
      sourceId = parsed.sourceId;
      numbers.add(number);
    }
    final disc = _entries[sourceId]?.view;
    return disc == null ? null : (disc: disc, tracks: numbers);
  }

  /// Whether the user set anything of [disc] by hand.
  bool isEdited(AudioDisc disc) =>
      !(_entries[disc.sourceId]?.edits.isEmpty ?? true);

  /// Drops what the user set by hand for [disc], so what was found shows
  /// again.
  Future<void> resetEdits(AudioDisc disc) async {
    final entry = _entries[disc.sourceId];
    if (entry == null) return;
    entry.edits = DiscEdits.none;
    _publish(entry);
    notifyListeners();
    await store.saveEdits(entry.toc.musicBrainzDiscId, DiscEdits.none);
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

  /// What is being done to the tracks of discs being ripped, by location, for
  /// the library's rows.
  final ValueNotifier<Map<String, SourceWork>> trackWork = ValueNotifier(
    const {},
  );

  final Map<String, SourceWork> _discWork = {};
  final Map<String, Timer> _clearing = {};

  /// How long a finished rip's marks stay in the library.
  static const marksStay = Duration(seconds: 8);

  /// Shows how far the rip of [disc] is, from its [state], on the disc and
  /// its tracks. The marks of a rip that has ended go after [marksStay].
  void showRip(AudioDisc disc, RipState state) {
    final text = strings();
    final numbers = disc.trackNumbers.toList();
    final work = <String, SourceWork>{};
    final ended =
        state.phase == RipPhase.done || state.phase == RipPhase.stopped;
    for (final (i, number) in numbers.indexed) {
      final position = i + 1;
      final location = locationOf(disc.sourceId, number);
      work[location] = switch (state.phase) {
        RipPhase.ripping when position < state.track => SourceWork(
          label: text.ripWorkDone,
        ),
        RipPhase.ripping when position == state.track =>
          state.step == RipStep.tagging
              ? SourceWork(label: text.ripWorkTagging, fraction: 1)
              : SourceWork(
                  label: text.ripWorkRipping((state.fraction * 100).round()),
                  fraction: state.fraction,
                ),
        RipPhase.ripping => SourceWork(label: text.ripWaiting),
        RipPhase.done when state.failed.contains(number) => SourceWork(
          label: text.ripWorkFailed,
        ),
        RipPhase.done => SourceWork(label: text.ripWorkDone),
        RipPhase.stopped when position < state.track => SourceWork(
          label: text.ripWorkDone,
        ),
        _ => SourceWork(label: text.ripWorkStopped),
      };
    }
    if (state.phase == RipPhase.ripping) {
      _discWork[disc.sourceId] = SourceWork(
        label: text.ripWorkDisc(state.track, state.total),
        fraction: state.overall,
      );
    } else if (ended) {
      _discWork[disc.sourceId] = SourceWork(
        label: state.phase == RipPhase.done
            ? text.ripWorkDiscDone
            : text.ripWorkDiscStopped,
      );
    } else {
      work.clear();
      _discWork.remove(disc.sourceId);
    }
    trackWork.value = {
      for (final entry in trackWork.value.entries)
        if (!entry.key.startsWith("amped-source://${disc.sourceId}/"))
          entry.key: entry.value,
      ...work,
    };
    _clearing.remove(disc.sourceId)?.cancel();
    if (ended) {
      _clearing[disc.sourceId] = Timer(marksStay, () => clearRip(disc));
    }
    if (!_disposed) notifyListeners();
  }

  /// Takes the marks of a rip off [disc] and its tracks.
  void clearRip(AudioDisc disc) {
    _clearing.remove(disc.sourceId)?.cancel();
    _discWork.remove(disc.sourceId);
    trackWork.value = {
      for (final entry in trackWork.value.entries)
        if (!entry.key.startsWith("amped-source://${disc.sourceId}/"))
          entry.key: entry.value,
    };
    if (!_disposed) notifyListeners();
  }

  /// What to tell the user when the rip of [disc] has ended in [state], or
  /// null while it goes on.
  ({String title, String body})? noticeFor(AudioDisc disc, RipState state) {
    final text = strings();
    final name = labelOf(disc);
    switch (state.phase) {
      case RipPhase.done:
        final failed = state.failed.length;
        return (
          title: text.ripNoticeDoneTitle(name),
          body: [
            text.ripNoticeDoneBody(state.written, state.outputFolder ?? ""),
            if (failed > 0) text.ripNoticeFailedTracks(failed),
          ].join(" "),
        );
      case RipPhase.stopped:
        return (
          title: text.ripNoticeStoppedTitle(name),
          body: text.ripNoticeStoppedBody(state.written),
        );
      case RipPhase.folderFailed:
        return (
          title: text.ripNoticeFolderTitle(name),
          body: text.ripNoticeFolderBody,
        );
      case RipPhase.idle:
      case RipPhase.ripping:
        return null;
    }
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
            hasMenu: true,
            work: _discWork[entry.id],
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
  /// track as WAV. A track that was read before plays from its file at once;
  /// any other is read from the disc into a file that is as long as the
  /// track from the start, and this returns as soon as [primeBytes] of it
  /// are there, while the rest is still being read (drive speed is many
  /// times playback speed, so the player stays behind the read). Throws when
  /// the disc is gone or the start of the track cannot be read.
  Future<String> resolve(String location) {
    final parsed = SourceLocation.parse(location);
    final number = int.tryParse(parsed?.itemId ?? "");
    final entry = parsed == null ? null : _entries[parsed.sourceId];
    if (parsed == null || number == null || entry == null) {
      return Future.error(
        DiscReadException("The disc of $location is not in the drive"),
      );
    }
    final reading = _reads[location];
    if (reading != null) return reading.ready.future;
    final read = _TrackRead(entry.id, _trackFile(entry, number));
    _reads[location] = read;
    unawaited(
      _read(entry, number, read).whenComplete(() {
        // A block: the future that remove returns would be waited for.
        _reads.remove(location);
      }),
    );
    return read.ready.future;
  }

  File _trackFile(_Entry entry, int number) =>
      File(p.join(cacheFolder.path, entry.id, "$number.wav"));

  /// The file that says the WAV beside it holds the whole track.
  File _doneMark(File wav) => File("${wav.path}.done");

  /// Reads a track into [read]'s file. The file has the track's full length
  /// from the first byte on, so the player sees its true duration and reads
  /// zeros (silence) where the disc has not been read yet; a seek past what
  /// has been read plays silence until the read gets there.
  Future<void> _read(_Entry entry, int number, _TrackRead read) async {
    final target = read.file;
    RandomAccessFile? file;
    var written = 0;
    try {
      if (await target.exists() && await _doneMark(target).exists()) {
        read.ready.complete(target.path);
        return;
      }
      await target.parent.create(recursive: true);
      await _doneMark(target).delete().catchError((Object _) => target);
      final pcm = await reader.open(entry.disc, number);
      final length = pcm.dataLength;
      final prime = min(primeBytes, length);
      file = await target.open(mode: FileMode.write);
      await file.writeFrom(cdWavHeader(length));
      await file.truncate(cdWavHeaderBytes + length);
      await file.setPosition(cdWavHeaderBytes);
      await for (final chunk in pcm.readPcm()) {
        if (read.cancelled) throw const DiscReadException("The disc is gone");
        final room = length - written;
        if (room <= 0) break;
        final part = chunk.length > room ? chunk.sublist(0, room) : chunk;
        await file.writeFrom(part);
        written += part.length;
        if (written >= prime && !read.ready.isCompleted) {
          read.ready.complete(target.path);
        }
      }
      if (written < length) {
        throw DiscReadException(
          "The track ended after $written of $length bytes",
        );
      }
      await file.close();
      file = null;
      await _doneMark(target).writeAsString("");
      if (!read.ready.isCompleted) read.ready.complete(target.path);
    } on Object catch (error) {
      try {
        await file?.truncate(cdWavHeaderBytes + written);
        await file?.close();
      } on Object {
        // The file is lost either way.
      }
      if (read.ready.isCompleted) {
        // Playing already: the file now ends where the reading did, so the
        // player ends the track there instead of playing silence.
        if (!read.cancelled) {
          Arcane.log(
            "Could not read the rest of a track from the disc",
            level: Level.warning,
            module: "AudioCdService",
            metadata: {"track": number, "error": "$error"},
          );
        }
      } else {
        await target.delete().catchError((Object _) => target);
        read.ready.completeError(error);
      }
    } finally {
      read.finished.complete();
    }
  }

  /// The cover of the disc that [location] is a track of, or null.
  Future<Uint8List?> artwork(String location) async {
    final parsed = SourceLocation.parse(location);
    return parsed == null ? null : _entries[parsed.sourceId]?.cover;
  }

  void _forget(String id) {
    final folder = Directory(p.join(cacheFolder.path, id));
    final stopping = [
      for (final read in _reads.values)
        if (read.entryId == id) read.cancel(),
    ];
    unawaited(
      Future.wait(stopping)
          .then((_) => folder.delete(recursive: true))
          .then<void>((_) {})
          .catchError((Object error) {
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
    for (final timer in _clearing.values) {
      timer.cancel();
    }
    _clearing.clear();
    monitor.removeListener(_sync);
    for (final id in _entries.keys) {
      _forget(id);
    }
    for (final entry in _entries.values) {
      entry.library.dispose();
    }
    _entries.clear();
    store.close();
    super.dispose();
  }
}

/// A track being read from the disc into its file.
class _TrackRead {
  _TrackRead(this.entryId, this.file);

  final String entryId;
  final File file;

  /// Completes with the file's path once enough is read to start playing.
  final Completer<String> ready = Completer<String>();

  /// Completes when the reading has stopped and the file is closed.
  final Completer<void> finished = Completer<void>();
  bool cancelled = false;

  /// Stops the reading; completes when it has.
  Future<void> cancel() {
    cancelled = true;
    return finished.future;
  }
}

class _Entry {
  _Entry(this.id, this.disc, this.found);

  final String id;
  final InsertedDisc disc;
  final MediaLibrary library = MediaLibrary();

  /// What the disc itself says, or what a lookup found.
  DiscMetadata found;

  /// What the user set by hand, over [found].
  DiscEdits edits = DiscEdits.none;
  Uint8List? cover;

  AudioToc get toc => disc.audio!;

  /// What is shown: [found] with the user's [edits] on top.
  DiscMetadata get metadata => edits.applyTo(found);

  AudioDisc get view => AudioDisc(
    disc: disc,
    sourceId: id,
    metadata: metadata,
    cover: cover,
  );
}
