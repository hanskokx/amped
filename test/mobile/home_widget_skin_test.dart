import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped/src/mobile/home_widget_skin.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:flutter_test/flutter_test.dart";

/// A sheet whose pixels [paint] colors in blocks.
Future<ui.Image> _sheet(
  int width,
  int height,
  void Function(ui.Canvas canvas) paint,
) {
  final recorder = ui.PictureRecorder();
  paint(ui.Canvas(recorder));
  return recorder.endRecording().toImage(width, height);
}

void _fill(ui.Canvas canvas, int color, int x, int y, int w, int h) =>
    canvas.drawRect(
      ui.Rect.fromLTWH(x.toDouble(), y.toDouble(), w + 0.0, h + 0.0),
      ui.Paint()..color = ui.Color(color),
    );

/// The size of [png] and the color at ([x], [y]).
Future<(int, int, int)> _read(Uint8List png, {int x = 0, int y = 0}) async {
  final codec = await ui.instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  final data = (await image.toByteData())!;
  final at = (y * image.width + x) * 4;
  return (
    image.width,
    image.height,
    0xFF000000 |
        data.getUint8(at) << 16 |
        data.getUint8(at + 1) << 8 |
        data.getUint8(at + 2),
  );
}

const _red = 0xFFFF0000;
const _green = 0xFF00FF00;
const _blue = 0xFF0000FF;
const _gray = 0xFF808080;
const _white = 0xFFFFFFFF;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ClassicSkinData skin;

  setUpAll(() async {
    skin = ClassicSkinData(
      name: "Test",
      images: {
        // A red edge around a gray window.
        "main.bmp": await _sheet(275, 116, (canvas) {
          _fill(canvas, _red, 0, 0, 275, 116);
          _fill(canvas, _gray, 3, 3, 269, 110);
          // Art where skins draw their buttons' places.
          _fill(canvas, _blue, 16, 84, 90, 22);
        }),
        // Previous, play, pause, stop and next, 23 px apart.
        "cbuttons.bmp": await _sheet(136, 36, (canvas) {
          for (final (i, color) in [_red, _green, _blue, 0, _white].indexed) {
            if (color != 0) _fill(canvas, color, i * 23, 0, 23, 18);
          }
        }),
        "text.bmp": await _sheet(155, 18, (canvas) {
          _fill(canvas, 0xFF000000, 0, 0, 155, 18);
          _fill(canvas, _green, 0, 0, 130, 12);
        }),
      },
    );
  });

  test("the buttons are the skin's own, four times their size", () async {
    final pieces = await renderHomeWidgetSkin(skin, title: "A", artist: "B");
    expect(await _read(pieces["previous"]!), (92, 72, _red));
    expect(await _read(pieces["play"]!), (92, 72, _green));
    expect(await _read(pieces["pause"]!), (92, 72, _blue));
    expect(await _read(pieces["next"]!), (88, 72, _white));
  });

  test("the panel has the window's edge around its background", () async {
    final pieces = await renderHomeWidgetSkin(skin, title: "A", artist: "B");
    final panel = pieces["panel"]!;
    expect(await _read(panel), (256, 128, _red));
    expect(await _read(panel, x: 128, y: 64), (256, 128, _gray));
    expect(await _read(panel, x: 128, y: 1), (256, 128, _red));
    expect(await _read(panel, x: 254, y: 64), (256, 128, _red));
  });

  test("the track is written in the skin's letters", () async {
    final one = await renderHomeWidgetSkin(skin, title: "A", artist: "");
    final other = await renderHomeWidgetSkin(skin, title: "1", artist: "B");
    expect((await _read(one["track"]!)).$1, 416);
    expect((await _read(one["track"]!)).$2, 88);
    expect(one["track"], isNot(other["track"]));
  });

  test("art on the window stays off the panel", () async {
    final panel = (await renderHomeWidgetSkin(
      skin,
      title: "A",
      artist: "B",
    ))["panel"]!;
    for (var x = 16; x < 240; x += 16) {
      expect((await _read(panel, x: x, y: 64)).$3, _gray);
    }
  });

  test("a long title with no artist takes the second line", () async {
    Future<int> secondLine(String title) async {
      final pieces = await renderHomeWidgetSkin(
        skin,
        title: title,
        artist: "",
      );
      return (await _read(pieces["track"]!, x: 18, y: 50)).$3;
    }

    expect(await secondLine("A"), 0xFF000000);
    expect(await secondLine("A" * 30), _green);
  });

  test("a long title breaks between words", () async {
    final pieces = await renderHomeWidgetSkin(
      skin,
      title: "${"A" * 10} ${"A" * 15}",
      artist: "",
    );
    // Where the first line's sixteenth letter would be.
    expect((await _read(pieces["track"]!, x: 324, y: 18)).$3, 0xFF000000);
    expect((await _read(pieces["track"]!, x: 244, y: 50)).$3, _green);
  });

  test("a skin without the sheets has no pieces", () async {
    expect(
      await renderHomeWidgetSkin(
        ClassicSkinData(name: "Bare", images: const {}),
        title: "A",
        artist: "B",
      ),
      isEmpty,
    );
  });
}
