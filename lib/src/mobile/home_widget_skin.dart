import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:flutter/widgets.dart";

/// How many picture pixels a skin pixel takes.
const double _scale = 5;

/// The main window, in skin pixels. The Android layout `widget_skin.xml` is
/// divided up to match it.
const Size _window = Size(275, 116);

/// Where the track scrolls in the main window.
const Rect _marquee = Rect.fromLTWH(111, 27, 154, 6);

/// The window the player widget keeps the cover in, docked left of the main
/// one: its frame leaves an 82 pixel square at (11, 20).
const Size _art = Size(101, 116);

/// The pictures of [skin] the home widgets show in its own style, as PNGs: the
/// main `window` as the app draws it at rest, the same with a framed window for
/// the cover beside it (`player`), and the `state_playing`, `state_paused` and
/// `state_stopped` lamps. Empty when the skin can't draw
/// one of the usual size.
Future<Map<String, Uint8List>> renderHomeWidgetSkin(
  ClassicSkinData skin, {
  required String title,
  required String artist,
}) async {
  final main = skin.image("main.bmp");
  if (main == null ||
      main.width != _window.width ||
      main.height != _window.height ||
      skin.image("cbuttons.bmp") == null ||
      skin.image("text.bmp") == null) {
    return const {};
  }
  final state = skin.image("playpaus.bmp");
  final frame = skin.image("gen.bmp");
  void drawMain(Canvas canvas, Paint paint) {
    /// The crop [from] of the sheet [name] at [at], if the skin has it.
    void sprite(String name, Rect from, Offset at) {
      final sheet = skin.image(name);
      if (sheet == null) return;
      canvas.drawImageRect(sheet, from, at & from.size, paint);
    }

    canvas.drawImage(main, Offset.zero, paint);
    sprite("titlebar.bmp", const Rect.fromLTWH(27, 0, 275, 14), Offset.zero);
    sprite(
      "posbar.bmp",
      const Rect.fromLTWH(0, 0, 248, 10),
      const Offset(16, 72),
    );
    // Three quarters up, and centered.
    sprite(
      "volume.bmp",
      const Rect.fromLTWH(0, 15 * 20, 68, 13),
      const Offset(107, 57),
    );
    sprite(
      "balance.bmp",
      const Rect.fromLTWH(9, 0, 38, 13),
      const Offset(177, 57),
    );
    sprite(
      "shufrep.bmp",
      const Rect.fromLTWH(0, 61, 46, 12),
      const Offset(219, 58),
    );
    sprite(
      "shufrep.bmp",
      const Rect.fromLTWH(28, 0, 47, 15),
      const Offset(164, 89),
    );
    sprite(
      "shufrep.bmp",
      const Rect.fromLTWH(0, 0, 28, 15),
      const Offset(210, 89),
    );
    sprite(
      "monoster.bmp",
      const Rect.fromLTWH(29, 12, 27, 12),
      const Offset(212, 41),
    );
    sprite(
      "monoster.bmp",
      const Rect.fromLTWH(0, 12, 29, 12),
      const Offset(239, 41),
    );
    // Previous, play, pause, stop and next, then eject.
    sprite(
      "cbuttons.bmp",
      const Rect.fromLTWH(0, 0, 114, 18),
      const Offset(16, 88),
    );
    sprite(
      "cbuttons.bmp",
      const Rect.fromLTWH(114, 0, 22, 16),
      const Offset(136, 89),
    );
    _write(
      canvas,
      skin.textFont,
      [artist, title].where((part) => part.isNotEmpty).join(" - "),
      paint,
    );
  }

  return {
    "window": await _png(_window, drawMain),
    if (frame != null)
      "player": await _png(
        Size(_art.width + _window.width, _window.height),
        (canvas, paint) {
          _drawArtWindow(canvas, frame, skin.pledit.normalBg, paint);
          canvas.translate(_art.width, 0);
          drawMain(canvas, paint);
        },
      ),
    if (state != null)
      for (final (i, name) in const ["playing", "paused", "stopped"].indexed)
        "state_$name": await _png(const Size(9, 9), (canvas, paint) {
          canvas.drawImageRect(
            state,
            Rect.fromLTWH(i * 9, 0, 9, 9),
            const Rect.fromLTWH(0, 0, 9, 9),
            paint,
          );
        }),
  };
}

/// An empty window in the skin's frame, from the pieces of its `gen.bmp`, over
/// [background].
void _drawArtWindow(
  Canvas canvas,
  ui.Image frame,
  Color background,
  Paint paint,
) {
  void part(Rect from, Offset at) =>
      canvas.drawImageRect(frame, from, at & from.size, paint);

  canvas.drawRect(Offset.zero & _art, Paint()..color = background);
  // The sides, under the title bar and the bottom edge.
  for (var y = 20.0; y < _art.height - 14; y += 29) {
    part(const Rect.fromLTWH(127, 42, 11, 29), Offset(0, y));
    part(const Rect.fromLTWH(139, 42, 8, 29), Offset(_art.width - 8, y));
  }
  // The title bar: a plain fill between its two corners.
  for (var x = 25.0; x < _art.width - 25; x += 25) {
    part(const Rect.fromLTWH(104, 0, 25, 20), Offset(x, 0));
  }
  part(const Rect.fromLTWH(0, 0, 25, 20), Offset.zero);
  part(const Rect.fromLTWH(130, 0, 25, 20), Offset(_art.width - 25, 0));
  // The bottom edge: the outer ends of its two long corners.
  final bottom = _art.height - 14;
  part(const Rect.fromLTWH(0, 42, 50, 14), Offset(0, bottom));
  part(const Rect.fromLTWH(74, 57, 51, 14), Offset(50, bottom));
}

/// As much of [text] as fits the track's line, in the skin's letters.
void _write(Canvas canvas, TextFont font, String text, Paint paint) {
  var x = _marquee.left;
  for (final char in text.characters) {
    final width = TextFont.charWidth * TextFont.cellsOf(char);
    if (x + width > _marquee.right) return;
    font.paintGlyph(
      canvas,
      char,
      Rect.fromLTWH(x, _marquee.top, TextFont.charWidth, TextFont.charHeight),
      paint,
    );
    x += width;
  }
}

/// What [draw] draws in [size] skin pixels, scaled up with hard edges.
Future<Uint8List> _png(Size size, void Function(Canvas, Paint) draw) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(_scale);
  draw(
    canvas,
    Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(
    (size.width * _scale).round(),
    (size.height * _scale).round(),
  );
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}
