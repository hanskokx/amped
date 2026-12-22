import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets("the loader takes every bitmap of a new classic skin", (
    tester,
  ) async {
    final project = SkinProject.blank(SkinKind.classic, "Mine");
    await tester.runAsync(() async {
      final skin = await loadSkinFromArchive(
        ClassicSkinData(name: "none", images: const {}),
        project.exportArchive(),
      );
      for (final path in project.files.paths) {
        if (!path.endsWith(".bmp")) continue;
        final image = skin.image(path);
        expect(image, isNotNull, reason: path);
        final sheet = classicSheet(path.substring(0, path.length - 4))!;
        expect((image!.width, image.height), (sheet.width, sheet.height));
      }
      expect(skin.hasOwnGen, isTrue);
      expect(skin.numbersExtended, isFalse);
      expect(skin.pledit.normal.toARGB32(), 0xFF4FD1C5);
    });
  });
}
