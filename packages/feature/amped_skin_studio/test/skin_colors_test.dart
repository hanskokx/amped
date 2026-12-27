import "package:amped_skin_studio/src/editor/skin_colors.dart";
import "package:flutter_test/flutter_test.dart";

List<(int, int)> found(String path, String text) => [
  for (final c in skinColorsIn(path, text)) (c.line, c.color),
];

const pledit =
    "[Text]\n"
    "Normal=#4FD1C5\n"
    "Current=#E6EAF0\n"
    "NormalBG=#0F1216\n"
    "SelectedBG=#2E5C67\n"
    "Font=Arial\n";

void main() {
  test("the playlist's colors are found by their line", () {
    expect(found("PLEDIT.TXT", pledit), [
      (2, 0xFF4FD1C5),
      (3, 0xFFE6EAF0),
      (4, 0xFF0F1216),
      (5, 0xFF2E5C67),
    ]);
    expect(found("a/pledit.txt", "[text]\nmbfg = 00ff00\nMbBG=#000000"), [
      (2, 0xFF00FF00),
      (3, 0xFF000000),
    ]);
  });

  test("a line the player reads no color from has none", () {
    expect(
      found(
        "pledit.txt",
        "Normal=#112233\n[Text]\nFont=Arial\nNormal=\nCurrent=#\n"
            "; Normal=#112233\nOther=#112233\n[misc]\nNormal=#112233",
      ),
      isEmpty,
    );
    expect(found("readme.txt", pledit), isEmpty);
  });

  test("visualization colors are read as the player reads them", () {
    expect(found("viscolor.txt", "24, 33, 41, // bg\n\n12,\n300,0,0"), [
      (1, 0xFF182129),
      (4, 0xFFFF0000),
    ]);
    expect(found("viscolor.txt", "// 1 2 3"), [(1, 0xFF010203)]);
    final many = found("viscolor.txt", "1,2,3\n" * 25);
    expect(many.length, 24);
    expect(many.last.$1, 24);
  });

  test("a number too long to read counts as full", () {
    expect(found("viscolor.txt", "1,2,99999999999999999999"), [
      (1, 0xFF0102FF),
    ]);
  });

  test("each line knows the section it belongs to", () {
    SkinSection? at(String path, String text, String part) =>
        skinSectionAt(path, text, text.indexOf(part))?.section;
    expect(at("pledit.txt", "[Text]\nNormal=#000000", "Te"), SkinSection.text);
    expect(at("pledit.txt", "[ misc ]\n", "misc"), SkinSection.misc);
    expect(at("pledit.txt", "[other]\n", "other"), isNull);
    expect(at("pledit.txt", "[Text]\nNormal=#000000", "Normal"), isNull);
    expect(at("readme.txt", "[Text]", "Te"), isNull);

    final colors = [for (var i = 0; i < 25; i++) "$i,0,0"].join("\n");
    for (final (number, section) in const [
      (0, SkinSection.visBackground),
      (1, SkinSection.visDots),
      (2, SkinSection.visSpectrum),
      (17, SkinSection.visSpectrum),
      (18, SkinSection.visScope),
      (22, SkinSection.visScope),
      (23, SkinSection.visPeaks),
      (24, null),
    ]) {
      expect(
        at("viscolor.txt", colors, "$number,0,0"),
        section,
        reason: "color $number",
      );
    }
    expect(at("viscolor.txt", "// hi\n1,2,3", "hi"), isNull);
    expect(skinSectionAt("viscolor.txt", "1,2,3", 99), isNull);
    // Colors are numbered from 1, as the editor numbers its lines.
    expect(skinSectionAt("viscolor.txt", "1,2,3\n4,5,6", 6)?.number, 2);
  });

  test("a written color keeps the file's spelling", () {
    expect(
      withSkinColor("viscolor.txt", "24, 33, 41, // bg 7", 1, 0xFF010203),
      "1, 2, 3, // bg 7",
    );
    expect(
      withSkinColor(
        "pledit.txt",
        "[Text]\r\n Normal = 4fd1c5 \r\nA=1\r\n",
        2,
        0xFFAB0C00,
      ),
      "[Text]\r\n Normal = AB0C00 \r\nA=1\r\n",
    );
    expect(
      withSkinColor("pledit.txt", pledit, 2, 0xFFFF0000),
      pledit.replaceFirst("#4FD1C5", "#FF0000"),
    );
    expect(withSkinColor("pledit.txt", pledit, 6, 0xFFFF0000), pledit);
    expect(withSkinColor("pledit.txt", pledit, 99, 0xFFFF0000), pledit);
  });
}
