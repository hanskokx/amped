import "dart:async";
import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:flutter/widgets.dart";

/// How many picture pixels a skin pixel takes.
const double _scale = 4;

/// The window panel, in skin pixels, and its edge: what a widget keeps sharp
/// while the middle stretches.
const Size _panel = Size(64, 32);
const double _edge = 3;

/// The box the track is written in, in skin pixels.
const Size _track = Size(104, 22);

/// The pictures of [skin] the home widgets are built from in its own style, as
/// PNGs: the window `panel`, the `previous`, `play`, `pause` and `next`
/// buttons, and the `track` box. Empty when the skin lacks their sheets.
Future<Map<String, Uint8List>> renderHomeWidgetSkin(
  ClassicSkinData skin, {
  required String title,
  required String artist,
}) async {
  final main = skin.image("main.bmp");
  final buttons = skin.image("cbuttons.bmp");
  if (main == null || buttons == null || skin.image("text.bmp") == null) {
    return const {};
  }
  Future<Uint8List> button(int place, [double width = 23]) => _png(
    Size(width, 18),
    (canvas, paint) => canvas.drawImageRect(
      buttons,
      Rect.fromLTWH(place * 23, 0, width, 18),
      Rect.fromLTWH(0, 0, width, 18),
      paint,
    ),
  );
  return {
    "panel": await _png(
      _panel,
      (canvas, paint) => _drawPanel(canvas, main, paint),
    ),
    "previous": await button(0),
    "play": await button(1),
    "pause": await button(2),
    "next": await button(4, 22),
    "track": await _png(_track, (canvas, paint) {
      final font = skin.textFont;
      canvas.drawRect(
        Offset.zero & _track,
        Paint()..color = font.palette.paperAt(0),
      );
      _writeTrack(canvas, font, title.isEmpty ? "Amped" : title, artist, paint);
    }),
  };
}

/// The window in the skin's own colors: the typical color of its lower part,
/// inside an edge of the typical colors along the main window's sides, with
/// its real corners. Typical, as skins draw buttons and lettering all over the
/// window, which would streak when stretched. The top is the bottom turned
/// over, as the title bar covers the real one.
Future<void> _drawPanel(Canvas canvas, ui.Image main, Paint paint) async {
  final pixels = (await main.toByteData())!;
  final width = main.width;
  final height = main.height;
  final edge = _edge.toInt();

  /// The median color of the pixels in the box.
  Color typical(int left, int top, int columns, int rows) {
    final channels = [<int>[], <int>[], <int>[]];
    for (var y = top; y < top + rows; y++) {
      for (var x = left; x < left + columns; x++) {
        final at = (y * width + x) * 4;
        for (var c = 0; c < 3; c++) {
          channels[c].add(pixels.getUint8(at + c));
        }
      }
    }
    final [r, g, b] = [
      for (final channel in channels) (channel..sort())[channel.length ~/ 2],
    ];
    return Color.fromARGB(255, r, g, b);
  }

  void fill(Rect rect, Color color) => canvas.drawRect(
    rect,
    Paint()
      ..color = color
      ..isAntiAlias = false,
  );

  final inner = Size(_panel.width - 2 * _edge, _panel.height - 2 * _edge);
  final lower = height * 2 ~/ 3;
  fill(
    Offset.zero & _panel,
    typical(edge, lower, width - 2 * edge, height - lower - edge),
  );
  for (var i = 0; i < edge; i++) {
    final side = height - 2 * edge;
    final along = width - 2 * edge;
    fill(
      Rect.fromLTWH(i.toDouble(), _edge, 1, inner.height),
      typical(i, edge, 1, side),
    );
    fill(
      Rect.fromLTWH(_panel.width - _edge + i, _edge, 1, inner.height),
      typical(width - edge + i, edge, 1, side),
    );
    final bottom = typical(edge, height - edge + i, along, 1);
    fill(
      Rect.fromLTWH(_edge, _panel.height - _edge + i, inner.width, 1),
      bottom,
    );
    fill(Rect.fromLTWH(_edge, _edge - 1 - i, inner.width, 1), bottom);
  }
  for (final left in [true, false]) {
    final from = Rect.fromLTWH(
      left ? 0 : width - _edge,
      height - _edge,
      _edge,
      _edge,
    );
    final x = left ? 0.0 : _panel.width - _edge;
    canvas
      ..drawImageRect(
        main,
        from,
        Rect.fromLTWH(x, _panel.height - _edge, _edge, _edge),
        paint,
      )
      ..save()
      ..translate(0, _edge)
      ..scale(1, -1)
      ..drawImageRect(main, from, Rect.fromLTWH(x, 0, _edge, _edge), paint)
      ..restore();
  }
}

/// [title] and [artist] in the skin's letters, or a long title on both lines
/// when there is no artist.
void _writeTrack(
  Canvas canvas,
  TextFont font,
  String title,
  String artist,
  Paint paint,
) {
  var first = title.characters;
  var rest = artist.characters;
  if (rest.isEmpty) {
    final fits = _fitting(first);
    if (fits < first.length) {
      // Between words, unless one word fills the line.
      final chars = first.toList();
      final space = chars.lastIndexOf(" ", fits);
      final end = space > 0 ? space : fits;
      rest = first.skip(space > 0 ? end + 1 : end);
      first = first.take(end);
    }
  }
  _write(canvas, font, first, 4, paint);
  _write(canvas, font, rest, 12, paint);
}

/// How many of [text]'s first characters fit the box.
int _fitting(Characters text) {
  var x = 4.0;
  var fitting = 0;
  for (final char in text) {
    x += TextFont.charWidth * TextFont.cellsOf(char);
    if (x > _track.width - 4) break;
    fitting++;
  }
  return fitting;
}

/// As much of [text] as fits the box, [top] pixels down.
void _write(
  Canvas canvas,
  TextFont font,
  Characters text,
  double top,
  Paint paint,
) {
  var x = 4.0;
  for (final char in text.take(_fitting(text))) {
    font.paintGlyph(
      canvas,
      char,
      Rect.fromLTWH(x, top, TextFont.charWidth, TextFont.charHeight),
      paint,
    );
    x += TextFont.charWidth * TextFont.cellsOf(char);
  }
}

/// What [draw] draws in [size] skin pixels, scaled up with hard edges.
Future<Uint8List> _png(
  Size size,
  FutureOr<void> Function(Canvas, Paint) draw,
) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(_scale);
  await draw(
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
