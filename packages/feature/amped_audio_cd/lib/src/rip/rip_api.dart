import "dart:async";
import "dart:io";
import "dart:typed_data";

import "package:amped_core/amped_core.dart";
import "package:amped_disc/amped_disc.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_tags/amped_tags.dart";
import "package:path/path.dart" as p;

import "../classes/audio_disc.dart";
import "../settings/rip_settings.dart";
import "mp3_encoder.dart";
import "rip_step.dart";

/// Where the ripping is.
class RipProgress {
  const RipProgress({
    required this.index,
    required this.total,
    required this.fraction,
    this.step = RipStep.ripping,
  });

  /// What is being done to that track.
  final RipStep step;

  /// The track being copied, counted from 1 among the disc's tracks.
  final int index;
  final int total;

  /// How much of that track is done, 0 to 1.
  final double fraction;
}

/// What ripping a disc made.
class RipSummary {
  const RipSummary({
    required this.folder,
    required this.written,
    required this.failed,
  });

  /// The folder the tracks were written to.
  final Directory folder;
  final List<File> written;

  /// The numbers of the tracks the disc could not give.
  final List<int> failed;
}

/// Writes the tags of a ripped file.
typedef RipTagWriter = Future<void> Function(
  String path,
  Map<TagField, String> changes,
  List<EmbeddedPicture> pictures,
);

Future<void> _defaultWriteTags(
  String path,
  Map<TagField, String> changes,
  List<EmbeddedPicture> pictures,
) => writeFileTagsInBackground(path, changes, pictures: pictures);

/// Copies an audio CD to MP3, FLAC or WAV files: the tracks as the disc gives them, tagged
/// with what was found for the disc, in a folder named for the album.
class RipApi {
  RipApi({
    required this.reader,
    required this.encoder,
    required this.settings,
    required this.trackName,
    required this.fallbackAlbumName,
    this.addToLibrary,
    RipTagWriter? writeTags,
  }) : _writeTags = writeTags ?? _defaultWriteTags;

  final DiscAudioReader reader;
  final EncoderFactory encoder;

  /// The quality, and whether the cover goes in; read when each rip starts.
  final RipSettings settings;

  /// Adds the folder of a finished rip to the Media Library; null where there
  /// is none to add to. Called only when [settings] ask for it.
  final Future<void> Function(Directory folder)? addToLibrary;

  /// What a track nothing named is called.
  final String Function(int number) trackName;

  /// What an album nothing named is called.
  final String fallbackAlbumName;
  final RipTagWriter _writeTags;

  /// How many times a track the drive failed to read is tried.
  static const attempts = 2;

  /// Copies the tracks of [disc] into a folder of [destination]. A track the
  /// disc cannot give (a scratch) is left out and reported in the summary;
  /// the rest are still copied. Stops with a [CancelledError] when
  /// [isCancelled] turns true, keeping the finished tracks. [options] say how
  /// the rip is made; without them it is made as [settings] say.
  Future<Result<RipSummary, AppError>> rip(
    AudioDisc disc,
    Directory destination, {
    required void Function(RipProgress progress) onProgress,
    required bool Function() isCancelled,
    RipOptions? options,
  }) => guard(
    () async {
      final metadata = disc.metadata;
      // What was chosen when the rip began holds for all of it: the options
      // given, else the user's settings.
      final chosen = options ?? settings.options;
      final format = chosen.format;
      final quality = chosen.quality;
      final embedCover = chosen.embedCover;
      final embedLibrary = chosen.addToLibrary;
      final folder = Directory(
        p.join(
          destination.path,
          _clean(
            [
              ?metadata.artist,
              metadata.album ?? fallbackAlbumName,
            ].join(" - "),
          ),
        ),
      );
      await folder.create(recursive: true);
      final numbers = disc.trackNumbers.toList();
      final written = <File>[];
      final failed = <int>[];
      for (final (position, number) in numbers.indexed) {
        if (isCancelled()) throw const _Stopped();
        void report(double fraction, {RipStep step = RipStep.ripping}) =>
            onProgress(
              RipProgress(
                index: position + 1,
                total: numbers.length,
                fraction: fraction,
                step: step,
              ),
            );
        report(0);
        final file = await _track(
          disc,
          number,
          position + 1,
          disc.toc.tracks.length,
          folder,
          report,
          isCancelled,
          format,
          quality,
          embedCover,
        );
        if (file == null) {
          failed.add(number);
        } else {
          written.add(file);
        }
      }
      if (embedLibrary && written.isNotEmpty) await _addToLibrary(folder);
      return RipSummary(folder: folder, written: written, failed: failed);
    },
    map: (error) => error is _Stopped ? const CancelledError("Stopped") : null,
  );

  Future<File?> _track(
    AudioDisc disc,
    int number,
    int position,
    int total,
    Directory folder,
    void Function(double, {RipStep step}) report,
    bool Function() isCancelled,
    RipFormat format,
    Mp3Quality quality,
    bool embedCover,
  ) async {
    final info = disc.metadata.track(number);
    final title = info?.title ?? trackName(number);
    final name = _clean(
      "${number.toString().padLeft(2, "0")} - $title",
    );
    final target = _free(folder, name, format.extension);
    final part = File("${target.path}.part");
    for (var attempt = 1; attempt <= attempts; attempt++) {
      try {
        await _encode(disc, number, part, report, isCancelled, format, quality);
        await part.rename(target.path);
        report(1, step: RipStep.tagging);
        await _tag(disc, number, target, total, title, embedCover: embedCover);
        return target;
      } on DiscReadException catch (error) {
        await _discard(part);
        Arcane.log(
          "Could not read the track from the disc",
          level: Level.warning,
          module: "RipApi",
          metadata: {
            "track": "$number",
            "attempt": "$attempt",
            "error": error.message,
          },
        );
      } on Object {
        await _discard(part);
        rethrow;
      }
    }
    return null;
  }

  Future<void> _encode(
    AudioDisc disc,
    int number,
    File part,
    void Function(double) report,
    bool Function() isCancelled,
    RipFormat format,
    Mp3Quality quality,
  ) async {
    final pcm = await reader.open(disc.disc, number);
    final mp3 = encoder(format, quality);
    final sink = part.openWrite();
    try {
      var read = 0;
      var held = Uint8List(0);
      await for (final chunk in pcm.readPcm()) {
        if (isCancelled()) throw const _Stopped();
        read += chunk.length;
        final bytes = held.isEmpty
            ? chunk
            : (BytesBuilder(copy: false)
                    ..add(held)
                    ..add(chunk))
                  .takeBytes();
        // A frame is a sample of each channel: four bytes.
        final whole = bytes.length - bytes.length % 4;
        held = Uint8List.sublistView(bytes, whole);
        if (whole > 0) {
          sink.add(await _frames(mp3, Uint8List.sublistView(bytes, 0, whole)));
        }
        report(pcm.dataLength == 0 ? 1 : read / pcm.dataLength);
      }
      sink.add(await mp3.flush());
      await sink.close();
      final header = await mp3.header();
      if (header.isNotEmpty) await _overwriteStart(part, header);
    } on Object {
      await sink.close().catchError((Object _) {});
      rethrow;
    } finally {
      mp3.close();
    }
  }

  Future<Uint8List> _frames(PcmEncoder mp3, Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    final count = bytes.length ~/ 4;
    final left = Int16List(count);
    final right = Int16List(count);
    for (var i = 0; i < count; i++) {
      left[i] = data.getInt16(i * 4, Endian.little);
      right[i] = data.getInt16(i * 4 + 2, Endian.little);
    }
    return mp3.encode(left, right);
  }

  Future<void> _tag(
    AudioDisc disc,
    int number,
    File file,
    int total,
    String title, {
    required bool embedCover,
  }) async {
    final metadata = disc.metadata;
    final info = metadata.track(number);
    final cover = embedCover ? disc.cover : null;
    try {
      await _writeTags(
        file.path,
        {
          TagField.title: title,
          TagField.track: "$number/$total",
          if (info?.artist ?? metadata.artist case final artist?)
            TagField.artist: artist,
          if (metadata.artist case final artist?) TagField.albumArtist: artist,
          TagField.album: metadata.album ?? fallbackAlbumName,
          if (metadata.year case final year?) TagField.year: "$year",
        },
        [
          if (cover != null)
            EmbeddedPicture(
              type: ArtworkType.frontCover,
              mimeType: cover.length > 1 && cover[0] == 0x89
                  ? "image/png"
                  : "image/jpeg",
              data: cover,
            ),
        ],
      );
    } on Object catch (error) {
      // The audio is good; only its tags are missing.
      Arcane.log(
        "Could not tag the ripped track",
        level: Level.warning,
        module: "RipApi",
        metadata: {"track": "$number", "error": "$error"},
      );
    }
  }

  /// Adds the ripped folder to the library. The files are ripped and tagged by
  /// now, so a library that can't take them is only logged.
  Future<void> _addToLibrary(Directory folder) async {
    final add = addToLibrary;
    if (add == null) return;
    try {
      await add(folder);
    } on Object catch (error) {
      Arcane.log(
        "Could not add the ripped folder to the library",
        level: Level.warning,
        module: "RipApi",
        metadata: {"error": "$error"},
      );
    }
  }

  /// Writes [bytes] over the start of [file]: a few megabytes, read and
  /// written back, because a file can't be opened for changing in place.
  Future<void> _overwriteStart(File file, Uint8List bytes) async {
    final all = await file.readAsBytes();
    if (all.length < bytes.length) return;
    all.setRange(0, bytes.length, bytes);
    await file.writeAsBytes(all);
  }

  Future<void> _discard(File part) async {
    try {
      if (await part.exists()) await part.delete();
    } on FileSystemException {
      // Nothing more to do about it.
    }
  }

  /// A file in [folder] called [name] that is not there yet.
  File _free(Directory folder, String name, String extension) {
    var file = File(p.join(folder.path, "$name.$extension"));
    for (var n = 2; file.existsSync(); n++) {
      file = File(p.join(folder.path, "$name ($n).$extension"));
    }
    return file;
  }

  /// [name] without what a file name can't hold.
  static String _clean(String name) {
    final clean = name
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), "_")
        .trim()
        .replaceAll(RegExp(r"^\.+"), "");
    return clean.isEmpty ? "_" : clean;
  }
}

/// Thrown inside [RipApi.rip] to end it at the user's word.
class _Stopped implements Exception {
  const _Stopped();
}
