import "dart:io";

import "package:amped_skin/amped_skin.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  for (final name in ["..", ".", "...", " .. ", ". .", "", "../.."]) {
    test('a skin called "$name" stays in a folder of its own', () async {
      final support = Directory.systemTemp.createTempSync("skin_names");
      addTearDown(() => support.deleteSync(recursive: true));
      final kept = File("${support.path}/settings.json")
        ..writeAsStringSync("x");
      final skins = Directory("${support.path}/skins")..createSync();
      final other = File("${skins.path}/other/skin.xml")
        ..createSync(recursive: true);
      final registry = await SkinRegistry.load(skins);

      final info = await registry.installFolder(
        name,
        (target) async =>
            File("${target.path}/skin.xml").writeAsStringSync("new"),
      );

      expect(kept.existsSync(), isTrue);
      expect(other.existsSync(), isTrue);
      final folder = info.directory!;
      expect(folder.parent.path, skins.path);
      expect(
        folder.uri.pathSegments.lastWhere((s) => s.isNotEmpty),
        isNot(matches(r"^[. ]*$")),
      );

      await registry.remove(info);
      expect(kept.existsSync(), isTrue);
      expect(other.existsSync(), isTrue);
    });
  }
}
