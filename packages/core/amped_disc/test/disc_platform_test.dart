import "package:amped_disc/amped_disc.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test("the desktops have a monitor and a reader for audio CDs", () {
    for (final platform in [
      TargetPlatform.macOS,
      TargetPlatform.linux,
      TargetPlatform.windows,
    ]) {
      debugDefaultTargetPlatformOverride = platform;
      final monitor = DiscMonitor.forPlatform();
      expect(monitor, isNotNull, reason: "$platform");
      expect(DiscAudioReader.forPlatform(), isNotNull, reason: "$platform");
      monitor!.dispose();
    }
  });

  test("the phones have neither", () {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      debugDefaultTargetPlatformOverride = platform;
      expect(DiscMonitor.forPlatform(), isNull, reason: "$platform");
      expect(DiscAudioReader.forPlatform(), isNull, reason: "$platform");
    }
  });

  test("a track that is not on a macOS disc is refused", () {
    expect(
      () => const MacDiscAudioReader().open(
        const InsertedDisc(mountPath: "/nonexistent-disc", volumeName: "x"),
        3,
      ),
      throwsA(isA<DiscReadException>()),
    );
  });

  test("a disc is the one at its mount path", () {
    const a = InsertedDisc(mountPath: "/a", volumeName: "One");
    expect(a, const InsertedDisc(mountPath: "/a", volumeName: "Other"));
    expect(
      a.hashCode,
      const InsertedDisc(mountPath: "/a", volumeName: "x").hashCode,
    );
    expect(a, isNot(const InsertedDisc(mountPath: "/b", volumeName: "One")));
  });
}
