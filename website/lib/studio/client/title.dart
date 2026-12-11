/// The song title, drawn as the app's host draws it: a sharp line over the
/// picture, and the shape of its letters for the engine to melt into it.
library;

import "dart:js_interop";
import "dart:math";
import "dart:typed_data";

import "package:amped_preset/amped_preset.dart";
import "package:universal_web/web.dart" as web;

import "messages.dart";

/// The smallest the title's text is drawn, in the page's pixels.
const double titleMinSize = 11;

/// The size of the title's text in a picture whose shorter side is
/// [shortestSide], no smaller than [least].
double titleFontSize(double styleSize, double shortestSide, [double least = titleMinSize]) =>
    max(least, styleSize * shortestSide);

/// A line of text's height for each pixel of its size.
const double _lineHeight = 1.15;

void _font(web.CanvasRenderingContext2D context, num size) {
  context
    ..font = "bold ${size}px Arial, Helvetica, sans-serif"
    ..textBaseline = "middle"
    ..textAlign = "left";
}

/// [title], cut short with "…" to fit in [room] pixels in the context's font.
(String, double) _fit(web.CanvasRenderingContext2D context, String title, double room) {
  var width = context.measureText(title).width;
  if (width <= room) return (title, width);
  final letters = title.runes.toList();
  var low = 0, high = letters.length;
  while (low < high) {
    final middle = (low + high + 1) ~/ 2;
    final cut = "${String.fromCharCodes(letters.take(middle))}…";
    if (context.measureText(cut).width <= room) {
      low = middle;
    } else {
      high = middle - 1;
    }
  }
  final cut = "${String.fromCharCodes(letters.take(low))}…";
  width = min(room, context.measureText(cut).width);
  return (cut, width);
}

final web.HTMLCanvasElement _letters = web.document.createElement("canvas") as web.HTMLCanvasElement;

/// The shape of [title]'s letters, [size] pixels high, for a picture
/// [pictureWidth] pixels wide.
Mask titleMask(String title, int size, int pictureWidth) {
  final margin = size / 4;
  final context = _letters.getContext("2d", {"willReadFrequently": true}.jsify()) as web.CanvasRenderingContext2D;
  _font(context, size);
  final room = max(1, (pictureWidth - 2 * margin).floor()).toDouble();
  final (line, measured) = _fit(context, title, room);
  final width = max(1, min(room, measured).ceil());
  final height = max(1, (size * _lineHeight).ceil());
  _letters
    ..width = width
    ..height = height;
  // Resizing a canvas forgets its font.
  _font(context, size);
  context
    ..fillStyle = "#fff".toJS
    ..fillText(line, 0, height / 2);
  final pixels = context.getImageData(0, 0, width, height).data.toDart;
  final alpha = Uint8List(width * height);
  for (var i = 0; i < alpha.length; i++) {
    alpha[i] = pixels[i * 4 + 3];
  }
  return Mask(title: title, alpha: alpha.toJS, width: width, height: height, margin: margin);
}

/// Draws [title] over the picture, which fills a canvas of [width] by
/// [height] pixels, [density] of them to one of the page's.
void paintTitle(
  web.CanvasRenderingContext2D context,
  String title,
  VisTitleStyle style, {
  required int width,
  required int height,
  required double density,
}) {
  if (style.alpha <= 0 || width < 8 || height < 8) return;
  final size = titleFontSize(style.size, min(width, height) / density) * density;
  final margin = size / 4;
  _font(context, size.round());
  final (line, lineWidth) = _fit(context, title, max(1, width - 2 * margin));
  final lineHeight = size * _lineHeight;
  final (left, top) = visTitlePlace(
    style,
    pictureWidth: width.toDouble(),
    pictureHeight: height.toDouble(),
    width: lineWidth,
    height: lineHeight,
    margin: margin,
  );
  final x = left.roundToDouble(), y = (top + lineHeight / 2).roundToDouble();
  // A dark edge all around, so that the line reads over bright pictures.
  final edge = max(density, size / 18);
  context.fillStyle = "rgba(0,0,0,${0.45 * style.alpha})".toJS;
  for (final (dx, dy) in [(-edge, 0.0), (edge, 0.0), (0.0, -edge), (0.0, edge), (edge, edge)]) {
    context.fillText(line, x + dx, y + dy);
  }
  final color = style.color.toRadixString(16).padLeft(6, "0");
  context
    ..globalAlpha = style.alpha
    ..fillStyle = "#$color".toJS
    ..fillText(line, x, y)
    ..globalAlpha = 1;
}
