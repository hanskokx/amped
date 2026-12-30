import "package:amped/src/common/amped_dialog.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "shell_harness.dart";
import "skin_bundle_archive.dart";

void main() {
  late ShellHarness h;

  setUpAll(enableFlutterWindowing);
  setUp(() async => h = await ShellHarness.start());
  tearDown(() => h.stop());

  test("adding a skin bundle opens the picker", () async {
    await h.shell.skins.importArchive(
      skinBundle(["One", "Two"]),
      fileName: "Pack.zip",
    );

    expect(
      h.shell.dialogManager.windows,
      contains(AmpedDialog.skinBundle),
    );
  });
}
