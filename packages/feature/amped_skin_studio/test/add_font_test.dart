import "dart:typed_data";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter_test/flutter_test.dart";

Uint8List _font() => Uint8List.fromList([0, 1, 0, 0, 0]);

SkinStudioController _modern() => SkinStudioController(
  SkinProject(
    kind: SkinKind.modern,
    name: "S",
    files: SkinFiles({
      "skin.xml": "<WasabiXML><elements></elements></WasabiXML>".codeUnits,
    }),
  ),
);

void main() {
  test("a font goes into fonts/, is declared and shows skin.xml", () {
    final c = _modern();
    addTearDown(c.dispose);
    final result = c.addFonts([
      ("/home/me/Pixel.ttf", _font()),
      (r"C:\fonts\Pixel.ttf", _font()),
      ("notes.ttf", Uint8List.fromList([1, 2, 3, 4])),
    ]);
    expect(result.added, ["fonts/Pixel.ttf", "fonts/Pixel copy.ttf"]);
    expect(result.rejected, ["notes.ttf"]);
    expect(c.activePath, "skin.xml");
    expect(c.textOf("skin.xml"), contains('file="fonts/Pixel.ttf"'));
    expect(c.textOf("skin.xml"), contains('file="fonts/Pixel copy.ttf"'));
    expect(c.isDirty("fonts/Pixel.ttf"), isTrue);
  });

  test("a font goes into the folder asked for", () {
    final c = _modern();
    addTearDown(c.dispose);
    expect(c.addFonts([("a.otf", _font())], folder: "type").added, [
      "type/a.otf",
    ]);
  });

  test("a classic skin takes no font", () {
    final c = SkinStudioController(SkinProject.blank(SkinKind.classic, "S"));
    addTearDown(c.dispose);
    expect(c.addFonts([("a.ttf", _font())]).added, isEmpty);
  });

  test("a new readme and license start with text to build on", () {
    final c = _modern();
    addTearDown(c.dispose);
    c
      ..createFile("readme.txt")
      ..createFile("license.txt");
    expect(c.textOf("readme.txt"), startsWith("S\n=\n"));
    expect(c.textOf("license.txt"), contains("Copyright (c)"));
    expect(c.project.unusedFiles(), isEmpty);
  });
}
