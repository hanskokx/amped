import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:flutter/widgets.dart";

/// How many picture pixels a skin pixel takes.
const double _scale = 5;

/// The window the Album art widget keeps the cover in, in skin pixels: its
/// frame leaves an 82 pixel square at (11, 20). The Android layout
/// `widget_artwork_skin.xml` is divided up to match.
const Size _window = Size(101, 116);

/// The pictures of [skin] the home widgets show in its own style, as PNGs: the
/// empty `art` window in the skin's frame. Empty when the skin has no frame.
Future<Map<String, Uint8List>> renderHomeWidgetSkin(
  ClassicSkinData skin,
) async {
  final frame = skin.image("gen.bmp");
  if (frame == null) return const {};
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(_scale);
  _drawWindow(canvas, frame, skin.pledit.normalBg);
  final picture = recorder.endRecording();
  final image = await picture.toImage(
    (_window.width * _scale).round(),
    (_window.height * _scale).round(),
  );
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return {
    "art": data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  };
}

/// An empty window in the skin's frame, from the pieces of its `gen.bmp`, over
/// [background].
void _drawWindow(Canvas canvas, ui.Image frame, Color background) {
  final paint = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;
  void part(Rect from, Offset at) =>
      canvas.drawImageRect(frame, from, at & from.size, paint);

  canvas.drawRect(Offset.zero & _window, Paint()..color = background);
  // The sides, under the title bar and the bottom edge.
  for (var y = 20.0; y < _window.height - 14; y += 29) {
    part(const Rect.fromLTWH(127, 42, 11, 29), Offset(0, y));
    part(const Rect.fromLTWH(139, 42, 8, 29), Offset(_window.width - 8, y));
  }
  // The title bar: a plain fill between its two corners.
  for (var x = 25.0; x < _window.width - 25; x += 25) {
    part(const Rect.fromLTWH(104, 0, 25, 20), Offset(x, 0));
  }
  part(const Rect.fromLTWH(0, 0, 25, 20), Offset.zero);
  part(const Rect.fromLTWH(130, 0, 25, 20), Offset(_window.width - 25, 0));
  // The bottom edge: the outer ends of its two long corners.
  final bottom = _window.height - 14;
  part(const Rect.fromLTWH(0, 42, 50, 14), Offset(0, bottom));
  part(const Rect.fromLTWH(74, 57, 51, 14), Offset(50, bottom));
}
