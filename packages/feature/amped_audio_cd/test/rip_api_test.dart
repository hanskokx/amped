import "dart:io";
import "dart:typed_data";

import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_disc/amped_disc.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_tags/amped_tags.dart";
import "package:flutter_test/flutter_test.dart";
import "package:path/path.dart" as p;

import "fakes.dart";

AudioDisc _album({Uint8List? cover}) => AudioDisc(
  disc: disc(),
  sourceId: "disc-1",
  cover: cover,
  metadata: DiscLookupApi.parseDiscId(
    discAnswer(twoTrackToc().musicBrainzDiscId),
    twoTrackToc().musicBrainzDiscId,
  )!,
);

void main() {
  late Directory folder;
  late List<(String, Map<TagField, String>, List<EmbeddedPicture>)> tagged;
  late List<FakeEncoder> encoders;
  late RipSettings settings;

  setUp(() {
    folder = tempFolder("rips");
    tagged = [];
    encoders = [];
    settings = RipSettings(MemoryKeyValueStore());
  });
  tearDown(() => folder.deleteSync(recursive: true));

  RipApi api(FakeReader reader) => RipApi(
    reader: reader,
    encoder: (format, quality) => FakeEncoder(quality).also(encoders.add),
    settings: settings,
    trackName: (n) => "Track $n",
    fallbackAlbumName: "Audio CD",
    writeTags: (path, changes, pictures) async =>
        tagged.add((path, changes, pictures)),
  );

  test("each track becomes a tagged MP3 in a folder for the album", () async {
    final progress = <RipProgress>[];
    final result = await api(FakeReader()).rip(
      _album(cover: Uint8List.fromList([0xff, 0xd8])),
      folder,
      onProgress: progress.add,
      isCancelled: () => false,
    );

    final summary = result.value;
    expect(summary.failed, isEmpty);
    final names = summary.written.map((f) => p.basename(f.path)).toList();
    expect(names, ["01 - So What.mp3", "02 - Freddie Freeloader.mp3"]);
    expect(p.basename(summary.folder.path), "Miles Davis - Kind of Blue");
    expect(summary.written.first.readAsBytesSync(), [
      0xff, 0xfb, 0xff, 0xfb, 0x54, 0x41, 0x47, //
    ], reason: "frames of the two chunks, then the flush");
    expect(encoders.first.frames, 1000, reason: "4000 bytes of 4-byte frames");
    expect(encoders.every((e) => e.closed), isTrue);
    expect(progress.last.index, 2);
    expect(progress.last.fraction, 1);

    final (path, changes, pictures) = tagged.first;
    expect(path, summary.written.first.path);
    expect(changes[TagField.title], "So What");
    expect(changes[TagField.album], "Kind of Blue");
    expect(changes[TagField.albumArtist], "Miles Davis");
    expect(changes[TagField.track], "1/2");
    expect(changes[TagField.year], "1959");
    expect(pictures.single.type, ArtworkType.frontCover);
    expect(pictures.single.mimeType, "image/jpeg");
    expect(tagged[1].$2[TagField.artist], "Miles Davis & Co");
  });

  test("a scratched track is reported and the others are kept", () async {
    final result = await api(FakeReader(scratched: {1})).rip(
      _album(),
      folder,
      onProgress: (_) {},
      isCancelled: () => false,
    );

    final summary = result.value;
    expect(summary.failed, [1]);
    expect(summary.written, hasLength(1));
    expect(
      Directory(summary.folder.path).listSync().map((f) => p.basename(f.path)),
      ["02 - Freddie Freeloader.mp3"],
      reason: "no half-written file is left",
    );
  });

  test("a track that reads on the second try is kept", () async {
    final reader = _FlakyReader();
    final result = await api(reader).rip(
      _album(),
      folder,
      onProgress: (_) {},
      isCancelled: () => false,
    );
    expect(result.value.failed, isEmpty);
    expect(reader.opened.first, 1);
    expect(reader.opened.where((n) => n == 1), hasLength(2));
  });

  test("stopping ends the rip and keeps what was finished", () async {
    var done = 0;
    final result = await api(FakeReader()).rip(
      _album(),
      folder,
      onProgress: (progress) {
        if (progress.index == 2 && progress.fraction == 0) done++;
      },
      isCancelled: () => done > 0,
    );

    expect(result.error, isA<CancelledError>());
    final files = Directory(folder.path)
        .listSync(recursive: true)
        .whereType<File>()
        .map((f) => p.basename(f.path));
    expect(files, ["01 - So What.mp3"]);
  });

  test("names that a file system would refuse are cleaned", () async {
    final album = AudioDisc(
      disc: disc(),
      sourceId: "disc-1",
      metadata: const DiscMetadata(
        source: DiscMetadataSource.musicBrainz,
        album: "AC/DC: Live?",
        tracks: [DiscTrackInfo(number: 1, title: "Who Made Who/Who")],
      ),
    );
    final result = await api(FakeReader()).rip(
      album,
      folder,
      onProgress: (_) {},
      isCancelled: () => false,
    );
    final summary = result.value;
    expect(p.basename(summary.folder.path), "AC_DC_ Live_");
    expect(
      p.basename(summary.written.first.path),
      "01 - Who Made Who_Who.mp3",
    );
    expect(
      p.basename(summary.written.last.path),
      "02 - Track 2.mp3",
      reason: "an unnamed track is numbered",
    );
  });

  test("ripping the same disc again does not overwrite the first", () async {
    final reader = FakeReader();
    await api(reader).rip(
      _album(),
      folder,
      onProgress: (_) {},
      isCancelled: () => false,
    );
    final again = await api(reader).rip(
      _album(),
      folder,
      onProgress: (_) {},
      isCancelled: () => false,
    );
    expect(p.basename(again.value.written.first.path), "01 - So What (2).mp3");
  });

  test("one track can be ripped, and is numbered among all of them", () async {
    final result = await api(FakeReader()).rip(
      _album().limitedTo({2}),
      folder,
      onProgress: (_) {},
      isCancelled: () => false,
    );
    final summary = result.value;
    expect(summary.written.map((f) => p.basename(f.path)), [
      "02 - Freddie Freeloader.mp3",
    ]);
    expect(tagged.single.$2[TagField.track], "2/2");
  });

  test("options given for a rip win over the settings", () async {
    await settings.setVbr(false);
    final result = await api(FakeReader()).rip(
      _album(),
      folder,
      onProgress: (_) {},
      isCancelled: () => false,
      options: settings.options.copyWith(vbr: true, vbrQuality: 6),
    );
    expect(result.isSuccess, isTrue);
    expect(encoders.first.quality!.vbr, isTrue);
    expect(encoders.first.quality!.vbrQuality, 6);
    expect(settings.vbr, isFalse, reason: "the settings are not touched");
  });

  for (final (format, extension) in [
    (RipFormat.flac, "flac"),
    (RipFormat.wav, "wav"),
  ]) {
    test("a rip can make ${format.name} files", () async {
      final result = await api(FakeReader()).rip(
        _album(),
        folder,
        onProgress: (_) {},
        isCancelled: () => false,
        options: settings.options.copyWith(format: format),
      );
      expect(
        result.value.written.map((f) => p.basename(f.path)),
        ["01 - So What.$extension", "02 - Freddie Freeloader.$extension"],
      );
      expect(tagged.first.$1, endsWith(".$extension"));
    });
  }

  test(
    "the format of the settings is used unless options say otherwise",
    () async {
      await settings.setFormat(RipFormat.wav);
      final result = await api(FakeReader()).rip(
        _album(),
        folder,
        onProgress: (_) {},
        isCancelled: () => false,
      );
      expect(p.extension(result.value.written.first.path), ".wav");
    },
  );

  test("each track is ripped, then tagged, and progress says which", () async {
    final progress = <RipProgress>[];
    await api(FakeReader()).rip(
      _album(),
      folder,
      onProgress: progress.add,
      isCancelled: () => false,
    );
    final first = progress.where((p) => p.index == 1).toList();
    expect(first.first.step, RipStep.ripping);
    expect(first.last.step, RipStep.tagging);
    expect(
      first.indexWhere((p) => p.step == RipStep.tagging),
      greaterThan(first.lastIndexWhere((p) => p.step == RipStep.ripping)),
    );
  });
  test(
    "an album is added to the library; a failing library is only logged",
    () async {
      final added = <String>[];
      RipApi withLibrary(Future<void> Function(Directory) add) => RipApi(
        reader: FakeReader(),
        encoder: (format, quality) => FakeEncoder(quality),
        settings: settings,
        trackName: (n) => "Track $n",
        fallbackAlbumName: "Audio CD",
        writeTags: (path, changes, pictures) async {},
        addToLibrary: add,
      );
      final options = settings.options.copyWith(addToLibrary: true);

      final result = await withLibrary((f) async => added.add(f.path)).rip(
        _album(),
        folder,
        onProgress: (_) {},
        isCancelled: () => false,
        options: options,
      );
      expect(added, [result.value.folder.path]);

      final again =
          await withLibrary(
            (f) async => throw const FileSystemException("no"),
          ).rip(
            _album(),
            folder,
            onProgress: (_) {},
            isCancelled: () => false,
            options: options,
          );
      expect(again.value.failed, isEmpty);
    },
  );
}

class _FlakyReader extends FakeReader {
  bool _failed = false;

  @override
  Future<TrackPcm> open(InsertedDisc disc, int number) async {
    opened.add(number);
    final bytes = Uint8List(400);
    final first = !_failed && number == 1;
    _failed = _failed || first;
    return FakePcm([bytes, bytes], failAfter: first ? 1 : null);
  }
}

extension on FakeEncoder {
  FakeEncoder also(void Function(FakeEncoder) use) {
    use(this);
    return this;
  }
}
