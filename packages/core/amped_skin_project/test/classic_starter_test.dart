import "package:amped_skin_project/amped_skin_project.dart";
import "package:test/test.dart";

void main() {
  group("a new classic skin", () {
    final project = SkinProject.blank(SkinKind.classic, "Mine");

    test("has every sheet the loader reads, at its full size", () {
      for (final sheet in classicSheets) {
        if (sheet.name == "nums_ex") continue;
        final bytes = project.files.read("${sheet.name}.bmp");
        expect(bytes, isNotNull, reason: sheet.name);
        expect(imageSizeOf(bytes!), (
          sheet.width,
          sheet.height,
        ), reason: sheet.name);
      }
    });

    test("leaves out nums_ex, so the time uses numbers", () {
      expect(project.files.exists("nums_ex.bmp"), isFalse);
    });

    test("has the text files that color the playlist and visualizer", () {
      expect(project.files.readText("pledit.txt"), contains("[Text]"));
      expect(
        project.files.readText("viscolor.txt")!.trim().split("\n"),
        hasLength(24),
      );
    });

    test("has a picture for every tabled sprite", () {
      for (final sprite in classicSprites) {
        final sheet = classicSheet(sprite.sheet)!;
        expect(
          sprite.x + sprite.w,
          lessThanOrEqualTo(sheet.width),
          reason: sprite.id,
        );
        expect(
          sprite.y + sprite.h,
          lessThanOrEqualTo(sheet.height),
          reason: sprite.id,
        );
      }
    });

    test("is ready to export", () {
      expect(project.validate(), isEmpty);
    });

    test("comes out the same every time", () {
      expect(
        SkinProject.blank(SkinKind.classic, "Mine").exportArchive(),
        project.exportArchive(),
      );
    });
  });
}
