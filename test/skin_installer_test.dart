import "dart:io";

import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "shell_harness.dart";

void main() {
  late ShellHarness h;

  setUpAll(enableFlutterWindowing);
  setUp(() async => h = await ShellHarness.start());
  tearDown(() => h.stop());

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 300));

  test("a skin archive is installed and worn", () async {
    final skin = File("${h.dir.path}/Mine.wsz")
      ..writeAsBytesSync(
        File("packages/core/amped_classic_skin/assets/skins/Amped-Classic.wsz")
            .readAsBytesSync(),
      );
    await h.shell.skinInstaller.install(skin.path);
    await settle();
    expect(h.shell.skins.skins.any((s) => s.name.contains("Mine")), isTrue);
    expect(h.shell.songTitleOverride.value, isNull);
  });

  test(
    "a file that is no skin says so in the song title, for a while",
    () async {
      final junk = File("${h.dir.path}/junk.wsz")
        ..writeAsStringSync("not a zip");
      await h.shell.skinInstaller.install(junk.path);
      expect(h.shell.songTitleOverride.value, contains("junk.wsz"));
      // A notice does not replace what a control shows there.
      final shown = h.shell.songTitleOverride.value;
      await h.shell.skinInstaller.install(junk.path);
      expect(h.shell.songTitleOverride.value, shown);
      await Future<void>.delayed(const Duration(milliseconds: 4200));
      expect(h.shell.songTitleOverride.value, isNull);
    },
  );

  test("a file that is not there is only logged", () async {
    await h.shell.skinInstaller.install("${h.dir.path}/missing.wsz");
    expect(h.shell.songTitleOverride.value, isNull);
  });
}
