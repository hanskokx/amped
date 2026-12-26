import "dart:io";

import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

import "fakes.dart";

void main() {
  late RipSettings settings;

  setUp(() => settings = RipSettings(MemoryKeyValueStore()));

  test("a fresh install rips at a high variable bitrate with the cover", () {
    expect(settings.vbr, isTrue);
    expect(settings.vbrQuality, 2);
    expect(settings.bitrate, 192);
    expect(settings.embedCover, isTrue);
  });

  test(
    "the format is MP3 until chosen, and a stored unknown one is MP3",
    () async {
      final store = MemoryKeyValueStore();
      final settings = RipSettings(store);
      expect(settings.format, RipFormat.mp3);
      await settings.setFormat(RipFormat.flac);
      expect(RipSettings(store).format, RipFormat.flac);
      expect(RipSettings(store).options.format, RipFormat.flac);
      await store.setString("amped.rip_format", "ogg");
      expect(RipSettings(store).format, RipFormat.mp3);
    },
  );

  test("a change is kept and announced", () async {
    var notified = 0;
    settings.addListener(() => notified++);
    await settings.setVbr(false);
    await settings.setBitrate(320);
    await settings.setEmbedCover(false);
    expect(settings.quality.vbr, isFalse);
    expect(settings.quality.bitrate, 320);
    expect(settings.embedCover, isFalse);
    expect(notified, 3);
  });

  test(
    "a stored value that is not on offer falls back to the default",
    () async {
      final store = MemoryKeyValueStore();
      await store.setInt("amped.rip_bitrate", 17);
      await store.setInt("amped.rip_vbr_quality", 9);
      final read = RipSettings(store);
      expect(read.bitrate, RipSettings.defaultBitrate);
      expect(read.vbrQuality, RipSettings.defaultVbrQuality);
    },
  );

  test("a rip uses the quality chosen when it starts", () async {
    final folder = tempFolder("quality");
    addTearDown(() => folder.deleteSync(recursive: true));
    await settings.setVbr(false);
    await settings.setBitrate(128);
    final encoders = <FakeEncoder>[];
    final api = RipApi(
      reader: FakeReader(),
      encoder: (format, quality) {
        final encoder = FakeEncoder(quality);
        encoders.add(encoder);
        return encoder;
      },
      settings: settings,
      trackName: (n) => "Track $n",
      fallbackAlbumName: "Audio CD",
      writeTags: (path, changes, pictures) async {},
    );
    final result = await api.rip(
      AudioDisc(
        disc: disc(),
        sourceId: "disc-1",
        metadata: const DiscMetadata(source: DiscMetadataSource.none),
      ),
      folder,
      onProgress: (_) {},
      isCancelled: () => false,
    );
    expect(result.isSuccess, isTrue);
    expect(encoders.first.quality!.vbr, isFalse);
    expect(encoders.first.quality!.bitrate, 128);
  });

  group("adding the ripped folder to the library", () {
    late Directory folder;
    late List<String> added;

    setUp(() {
      folder = tempFolder("addlib");
      added = [];
    });
    tearDown(() => folder.deleteSync(recursive: true));

    Future<Result<RipSummary, AppError>> rip({
      Future<void> Function(List<String>)? add,
      FakeReader? reader,
    }) =>
        RipApi(
          reader: reader ?? FakeReader(),
          encoder: (format, quality) => FakeEncoder(quality),
          settings: settings,
          addToLibrary:
              add ??
              (locations) async {
                added.addAll(locations);
              },
          trackName: (n) => "Track $n",
          fallbackAlbumName: "Audio CD",
          writeTags: (path, changes, pictures) async {},
        ).rip(
          AudioDisc(
            disc: disc(),
            sourceId: "disc-1",
            metadata: const DiscMetadata(source: DiscMetadataSource.none),
          ),
          folder,
          onProgress: (_) {},
          isCancelled: () => false,
        );

    test("is on until turned off", () async {
      expect(settings.addToLibrary, isTrue);
      await settings.setAddToLibrary(false);
      await rip();
      expect(added, isEmpty);
    });

    test("hands the album folder over when asked", () async {
      await settings.setAddToLibrary(true);
      final result = await rip();
      expect(added, [result.value.folder.path]);
    });

    test("is not asked when nothing could be read", () async {
      await settings.setAddToLibrary(true);
      await rip(reader: FakeReader(scratched: {1, 2}));
      expect(added, isEmpty);
    });

    test("a library that fails does not fail the rip", () async {
      await settings.setAddToLibrary(true);
      final result = await rip(add: (_) async => throw StateError("no"));
      expect(result.isSuccess, isTrue);
      expect(result.value.written, hasLength(2));
    });
  });

  test("the folder and the template are kept, and can be cleared", () async {
    final store = MemoryKeyValueStore();
    final settings = RipSettings(store);
    expect(settings.folder, isNull);
    expect(settings.template, RipSettings.defaultTemplate);

    await settings.setFolder("/music");
    await settings.setTemplate("{title}");
    expect(RipSettings(store).folder, "/music");
    expect(RipSettings(store).options.template, "{title}");

    await settings.setFolder(null);
    await settings.setTemplate("  ");
    expect(settings.folder, isNull);
    expect(settings.templateText, "  ", reason: "what is typed is not undone");
    expect(settings.template, RipSettings.defaultTemplate);
  });
}
