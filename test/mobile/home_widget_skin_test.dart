import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped/src/mobile/home_widget_skin.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:flutter_test/flutter_test.dart";

/// A sheet of one [color].
Future<ui.Image> _sheet(int width, int height, int color) {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    ui.Paint()..color = ui.Color(color),
  );
  return recorder.endRecording().toImage(width, height);
}

/// The size of [png], and its color at the skin pixel ([x], [y]).
Future<(int, int, int)> _read(Uint8List png, [int x = 0, int y = 0]) async {
  final codec = await ui.instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  final data = (await image.toByteData())!;
  final at = ((y * 5 + 2) * image.width + x * 5 + 2) * 4;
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
const _black = 0xFF000000;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Map<String, ui.Image> sheets;

  setUpAll(() async {
    sheets = {
      "main.bmp": await _sheet(275, 116, _gray),
      "titlebar.bmp": await _sheet(344, 87, _red),
      "cbuttons.bmp": await _sheet(136, 36, _blue),
      // Black paper, and no ink: only the track test needs letters.
      "text.bmp": await _sheet(155, 18, _black),
    };
  });

  Future<Map<String, Uint8List>> render({
    Map<String, ui.Image> extra = const {},
    String title = "A",
    String artist = "",
  }) => renderHomeWidgetSkin(
    ClassicSkinData(name: "Test", images: {...sheets, ...extra}),
    title: title,
    artist: artist,
  );

  test("the window is the main window, five times its size", () async {
    final window = (await render())["window"]!;
    // The background, the title bar, a button and the track's line.
    expect(await _read(window, 4, 60), (1375, 580, _gray));
    expect((await _read(window, 100, 5)).$3, _red);
    for (final x in [20, 45, 70, 95, 115]) {
      expect((await _read(window, x, 95)).$3, _blue, reason: "button at $x");
    }
    expect((await _read(window, 112, 29)).$3, _black);
  });

  test("a sheet the skin lacks leaves the window plain there", () async {
    final window = (await render())["window"]!;
    // The position bar.
    expect((await _read(window, 100, 76)).$3, _gray);
    final other = (await render(
      extra: {"posbar.bmp": await _sheet(307, 10, _green)},
    ))["window"]!;
    expect((await _read(other, 100, 76)).$3, _green);
  });

  test("the play state has its own lamp", () async {
    final pieces = await render(
      extra: {"playpaus.bmp": await _sheet(42, 9, _green)},
    );
    for (final state in ["playing", "paused", "stopped"]) {
      expect((await _read(pieces["state_$state"]!)).$1, 45);
    }
  });

  test("the player docks a framed window for the cover beside it", () async {
    final player = (await render(
      extra: {"gen.bmp": await _sheet(194, 109, _green)},
    ))["player"]!;
    // Its title bar, sides and bottom, the hole for the cover, then the
    // main window.
    expect(await _read(player, 50, 5), (1880, 580, _green));
    expect((await _read(player, 4, 60)).$3, _green);
    expect((await _read(player, 97, 60)).$3, _green);
    expect((await _read(player, 50, 110)).$3, _green);
    expect((await _read(player, 50, 60)).$3, _black);
    expect((await _read(player, 101 + 4, 60)).$3, _gray);
    expect((await render())["player"], isNull);
  });

  test("a skin without the sheets, or of another size, has none", () async {
    expect(
      await renderHomeWidgetSkin(
        ClassicSkinData(name: "Bare", images: const {}),
        title: "A",
        artist: "",
      ),
      isEmpty,
    );
    expect(
      await render(extra: {"main.bmp": await _sheet(300, 200, _gray)}),
      isEmpty,
    );
  });
}
