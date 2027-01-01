import "dart:io";
import "dart:typed_data";

import "package:amped/src/mobile/device_bridge.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

import "mobile_harness.dart";

/// A phone that hands out a frame of every video it is asked for.
class _FrameBridge extends DeviceBridge {
  /// How many frames were asked for.
  int frames = 0;

  @override
  Future<Uint8List?> videoFrame(String path) async {
    frames++;
    return Uint8List.fromList([9, 9]);
  }
}

void main() {
  testWidgets(
    "a video without a poster shows a frame of itself when the library is "
    "set to",
    (tester) async {
      final bridge = _FrameBridge();
      final h = (await tester.runAsync(
        () => MobileHarness.start(bridge: bridge),
      ))!;
      addTearDown(() => tester.runAsync(h.stop));
      h.shell.supportFolder = () async => h.dir.path;

      Future<Uint8List?> coverOf(String location) =>
          tester.runAsync<Uint8List?>(() => h.shell.readCover(location));

      // Off by default: a video without a poster has no cover.
      expect(await coverOf("${h.dir.path}/a.mp4"), isNull);
      expect(bridge.frames, 0);

      // On: the frame stands in for the poster.
      await const LibraryViewSettings(videoThumbnails: true).save(
        Injector.instance<KeyValueStore>(),
      );
      await tester.runAsync(h.shell.readLibraryViewSettings);
      expect(h.shell.libraryViewSettings?.videoThumbnails, isTrue);
      expect(await coverOf("${h.dir.path}/a.mp4"), [9, 9]);
      // The frame is kept on disk: the phone is asked only once.
      expect(await coverOf("${h.dir.path}/a.mp4"), [9, 9]);
      expect(bridge.frames, 1);
      expect(
        Directory("${h.dir.path}/video_thumbnails").listSync(),
        isNotEmpty,
      );

      // A sound has no frame, whatever the setting.
      expect(await coverOf("${h.dir.path}/a.mp3"), isNull);
      expect(bridge.frames, 1);
    },
  );
}
