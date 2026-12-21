import "dart:io";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

import "synthetic_skin.dart";

/// The modern skin the studio makes from the bundled classic skin loads in
/// the modern loader, with the classic windows laid out.
void main() {
  testWidgets("a classic skin converted to modern loads", (tester) async {
    final classic =
        (SkinProject.openArchive(
                  File(
                    "../amped_classic_skin/assets/skins/Amped-Classic.wsz",
                  ).readAsBytesSync(),
                )
                as SkinOpened)
            .project;
    final done = classic.toModern() as ConversionDone;

    final dir = Directory.systemTemp.createTempSync("converted_skin");
    addTearDown(() => dir.deleteSync(recursive: true));
    for (final path in done.project.files.paths) {
      File("${dir.path}/$path")
        ..createSync(recursive: true)
        ..writeAsBytesSync(done.project.files.read(path)!);
    }
    final skin = (await tester.runAsync(() => WasabiSkinData.load(dir)))!;

    expect(skin.name, classic.name);
    for (final id in ["main", "eq", "pl"]) {
      final layout = skin.container(id)?.layout("normal");
      expect(layout, isNotNull, reason: id);
    }
    final main = skin.container("main")!.layout("normal")!;
    expect(nodeById(main.root, "Play"), isNotNull);
    expect(nodeById(main.root, "Seeker"), isNotNull);
    expect(skin.scripts, isEmpty);
  });
}
