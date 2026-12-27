import "dart:typed_data";

import "package:amped_preset/amped_preset.dart";
import "package:amped_preview_server/picture.dart";
import "package:test/test.dart";

const String source = """
amped-preset 1
name: Ring
title: off

color tint "Color" = #40c0ff

[shape ring]
points: 300
draw: lines
r = 0.5 + bass * 0.2 + rand() * 0.05
x = r * cos(i * tau)
y = r * sin(i * tau)
color = tint
""";

const SharedPreset ring = SharedPreset(source: source);

void main() {
  test("a picture is a 1200x630 PNG", () {
    final png = drawPicture(ring);
    expect(png.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
    final header = ByteData.sublistView(png, 16, 24);
    expect((header.getUint32(0), header.getUint32(4)), (1200, 630));
  });

  test("the same preset gives the same picture, random parts and all", () {
    expect(drawPicture(ring), drawPicture(ring));
  });

  test("the sender's settings change the picture", () {
    expect(
      drawPicture(const SharedPreset(source: source, values: {"tint": 0xff0000})),
      isNot(drawPicture(ring)),
    );
  });

  test("the title's switch is accepted", () {
    for (final title in [0, 1]) {
      expect(drawPicture(SharedPreset(source: source, values: {"@title": title})), isNotEmpty);
    }
  });

  test("a drawing past its limit is given up", () async {
    final painter = Painter(limit: const Duration(milliseconds: 1));
    expect(await painter.paint(ring), isNull);
  });

  test("a preset that does not parse has no picture", () async {
    expect(await Painter().paint(const SharedPreset(source: "nonsense")), isNull);
  });

  test("no more than the allowed drawings run at once, and all finish", () async {
    final painter = Painter();
    var most = 0;
    final all = [
      for (var i = 0; i < 5; i++) painter.paint(ring),
    ];
    most = painter.drawing;
    expect(await Future.wait(all), everyElement(isNotNull));
    expect(most, 2);
    expect(painter.drawing, 0);
  });
}
