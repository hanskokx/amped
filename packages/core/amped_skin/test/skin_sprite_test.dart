import "dart:ui" as ui;

import "package:amped_skin/amped_skin.dart";
import "package:flutter_test/flutter_test.dart";

const _blue = 0xFF0000FF;
const _grey = 0xFF808080;
const _red = 0xFFFF0000;

/// A 60×60 sheet that is blue around a grey sprite with a red top left pixel.
Future<ui.Image> _sheet() {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  void fill(ui.Rect rect, int color) => canvas.drawRect(
    rect,
    ui.Paint()
      ..color = ui.Color(color)
      ..isAntiAlias = false,
  );
  fill(const ui.Rect.fromLTWH(0, 0, 60, 60), _blue);
  fill(const ui.Rect.fromLTWH(20, 20, 25, 29), _grey);
  fill(const ui.Rect.fromLTWH(20, 20, 1, 1), _red);
  return recorder.endRecording().toImage(60, 60);
}

/// The ARGB pixels of what [paint] draws, [width] by [height], at [scale].
Future<List<List<int>>> _pixels(
  int width,
  int height,
  double scale,
  void Function(ui.Canvas canvas) paint,
) async {
  final recorder = ui.PictureRecorder();
  paint(ui.Canvas(recorder)..scale(scale));
  final image = await recorder.endRecording().toImage(width, height);
  final data = (await image.toByteData())!;
  return [
    for (var y = 0; y < height; y++)
      [
        for (var x = 0; x < width; x++)
          () {
            final rgba = data.getUint32((y * width + x) * 4);
            return ((rgba & 0xFF) << 24) | (rgba >> 8);
          }(),
      ],
  ];
}

void main() {
  final paint = ui.Paint()..filterQuality = ui.FilterQuality.none;

  // The bleeding this guards against only happens under Impeller
  // (`flutter test --enable-impeller`).
  testWidgets("tiles at a fractional scale show nothing around them", (
    tester,
  ) async {
    await tester.runAsync(() async {
      final sheet = await _sheet();
      for (final scale in [1.25, 1.5, 1.75]) {
        final width = (75 * scale).floor() - 1;
        final height = (87 * scale).floor() - 1;
        final pixels = await _pixels(width, height, scale, (canvas) {
          for (var x = 0; x < 3; x++) {
            for (var y = 0; y < 3; y++) {
              drawSkinSprite(
                canvas,
                sheet,
                const ui.Rect.fromLTWH(20, 20, 25, 29),
                ui.Rect.fromLTWH(x * 25, y * 29, 25, 29),
                paint,
              );
            }
          }
        });
        final blue = pixels.expand((row) => row).where((p) {
          return (p & 0xFF) > ((p >> 16) & 0xFF) + 8;
        });
        expect(blue, isEmpty, reason: "at $scale");
      }
    });
  });

  testWidgets("equal tiles side by side pick the same rows at 150%", (
    tester,
  ) async {
    await tester.runAsync(() async {
      // Every row of the tile has a colour of its own.
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      for (var y = 0; y < 20; y++) {
        canvas.drawRect(
          ui.Rect.fromLTWH(0, y.toDouble(), 40, 1),
          ui.Paint()
            ..color = ui.Color.fromARGB(255, y * 12, 255 - y * 12, 0)
            ..isAntiAlias = false,
        );
      }
      final sheet = await recorder.endRecording().toImage(40, 20);

      // The playlist's title bar: pieces of 25, 12 and 25 pixels.
      final pixels = await _pixels(224, 30, 1.5, (canvas) {
        var x = 0.0;
        for (final width in [25.0, 12.0, 25.0, 25.0, 25.0, 25.0]) {
          drawSkinSprite(
            canvas,
            sheet,
            ui.Rect.fromLTWH(3, 0, width, 20),
            ui.Rect.fromLTWH(x, 0, width, 20),
            paint,
          );
          x += width;
        }
      });

      // Not the screen columns two pieces share: whose they are is the
      // renderer's choice.
      const shared = {37, 55, 130};
      final columns = {
        for (var x = 0; x < 205; x++)
          if (!shared.contains(x)) [for (final row in pixels) row[x]].join(),
      };
      expect(columns, hasLength(1));
    });
  });

  testWidgets("sprites meeting partway across a pixel leave no line", (
    tester,
  ) async {
    await tester.runAsync(() async {
      final sheet = await _sheet();
      // As the playlist's bottom corners meet on a screen 480 pixels wide.
      const scale = 480 / 275;
      final pixels = await _pixels(64, 8, scale, (canvas) {
        for (var x = 0; x < 2; x++) {
          drawSkinSprite(
            canvas,
            sheet,
            const ui.Rect.fromLTWH(21, 21, 17, 10),
            ui.Rect.fromLTWH(x * 17, 0, 17, 10),
            ui.Paint()..filterQuality = ui.FilterQuality.none,
          );
        }
      });
      expect({for (final p in pixels[2].take(59)) p}, {_grey});
    });
  });

  testWidgets("a sprite is copied pixel for pixel", (tester) async {
    await tester.runAsync(() async {
      final sheet = await _sheet();
      final pixels = await _pixels(4, 4, 1, (canvas) {
        drawSkinSprite(
          canvas,
          sheet,
          const ui.Rect.fromLTWH(19, 19, 4, 4),
          const ui.Rect.fromLTWH(0, 0, 4, 4),
          paint,
        );
      });
      expect(pixels[0], [_blue, _blue, _blue, _blue]);
      expect(pixels[1], [_blue, _red, _grey, _grey]);
      expect(pixels[2], [_blue, _grey, _grey, _grey]);
    });
  });

  testWidgets("a crop reaching past the sheet draws as the sheet's own", (
    tester,
  ) async {
    await tester.runAsync(() async {
      final sheet = await _sheet();
      // A skin's bitmap may be smaller than the sprite asked of it.
      for (final src in const [
        ui.Rect.fromLTWH(55, 55, 10, 10),
        ui.Rect.fromLTWH(70, 70, 10, 10),
        ui.Rect.fromLTWH(20, 20, 25, 0),
      ]) {
        const dst = ui.Rect.fromLTWH(0, 0, 10, 10);
        final sprite = await _pixels(
          10,
          10,
          1,
          (canvas) => drawSkinSprite(canvas, sheet, src, dst, paint),
        );
        final direct = await _pixels(
          10,
          10,
          1,
          (canvas) => canvas.drawImageRect(sheet, src, dst, paint),
        );
        expect(sprite, direct, reason: "$src");
      }
    });
  });
}
