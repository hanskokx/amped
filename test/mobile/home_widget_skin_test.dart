import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped/src/mobile/home_widget_skin.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:flutter_test/flutter_test.dart";

const _green = 0xFF00FF00;
const _blue = 0xFF0000FF;

/// The size of [png], and its color at the skin pixel ([x], [y]).
Future<(int, int, int)> _read(Uint8List png, int x, int y) async {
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("the cover's window is framed from the skin's pieces", () async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      const ui.Rect.fromLTWH(0, 0, 194, 109),
      ui.Paint()..color = const ui.Color(_green),
    );
    final frame = await recorder.endRecording().toImage(194, 109);
    final art = (await renderHomeWidgetSkin(
      ClassicSkinData(
        name: "Test",
        images: {"gen.bmp": frame},
        pledit: const PlEditConfig(normalBg: ui.Color(_blue)),
      ),
    ))["art"]!;
    // Title bar, sides and bottom around the hole for the cover.
    expect(await _read(art, 50, 5), (505, 580, _green));
    expect((await _read(art, 4, 60)).$3, _green);
    expect((await _read(art, 97, 60)).$3, _green);
    expect((await _read(art, 50, 110)).$3, _green);
    expect((await _read(art, 50, 60)).$3, _blue);
  });

  test("a skin without the frame has no window", () async {
    expect(
      await renderHomeWidgetSkin(
        ClassicSkinData(name: "Bare", images: const {}),
      ),
      isEmpty,
    );
  });
}
