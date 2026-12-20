import "package:amped_audio_cd/amped_audio_cd.dart";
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
      encoder: (quality) {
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
}
