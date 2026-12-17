import "dart:async";
import "dart:math";
import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped_preset/amped_preset.dart";
import "package:flutter/widgets.dart";

/// The smallest the title's text is drawn, so that it can be read in a
/// small window.
const double visTitleMinSize = 11;

/// The size of the title's text in a picture whose shorter side is
/// [shortestSide], no smaller than [least].
double visTitleFontSize(
  VisTitleStyle style, {
  required double shortestSide,
  double least = visTitleMinSize,
}) => max(least, style.size * shortestSide);

/// What the line is held inside the picture by, for text of [size].
double _marginOf(double size) => size / 4;

/// The shape of [title]'s letters, [size] pixels high, for a module to melt
/// into a picture [pictureWidth] pixels wide.
Future<VisTitleMask> visTitleMask(
  String title, {
  required int size,
  required int pictureWidth,
}) async {
  final margin = _marginOf(size.toDouble());
  final line = _TitleCache._render(
    title,
    size,
    max(1, (pictureWidth - 2 * margin).floor()),
  ).$1;
  final width = line.width, height = line.height;
  final ByteData rgba;
  try {
    rgba = (await line.toByteData())!;
  } finally {
    line.dispose();
  }
  return VisTitleMask(
    title: title,
    alpha: Uint8List.fromList([
      for (var i = 3; i < rgba.lengthInBytes; i += 4) rgba.getUint8(i),
    ]),
    width: width,
    height: height,
    margin: margin,
  );
}

/// Draws [title] over the visualization's picture at [picture], in [style].
///
/// The line is rendered for the screen's own pixels, [pixels] of them to one
/// of the canvas's, so that it is sharp however small the picture itself is.
/// [origin] is where the canvas's origin is on the screen, in those pixels.
void paintVisTitle(
  Canvas canvas,
  Rect picture,
  String title,
  VisTitleStyle style, {
  required double pixels,
  Offset origin = Offset.zero,
}) {
  if (style.alpha <= 0 || picture.width < 8 || picture.height < 8) return;
  final size = visTitleFontSize(style, shortestSide: picture.shortestSide);
  final margin = _marginOf(size);
  final rendered = max(1, (size * pixels).round());
  // The size is rendered in whole pixels, which this makes up for.
  final scale = size / rendered;
  final line = _TitleCache.line(
    title,
    size: rendered,
    room: max(1, ((picture.width - 2 * margin) / scale).floor()),
  );
  final box = visTitleRect(
    picture,
    Size(line.width * scale, line.height * scale),
    style,
    margin: margin,
  );
  // On the screen's pixels, where text is sharpest.
  double snap(double at, double from) =>
      ((from + at * pixels).roundToDouble() - from) / pixels;
  final at = Rect.fromLTWH(
    snap(box.left, origin.dx),
    snap(box.top, origin.dy),
    box.width,
    box.height,
  );
  final source =
      Offset.zero & Size(line.width.toDouble(), line.height.toDouble());
  void draw(Rect dest, Color color) => canvas.drawImageRect(
    line,
    source,
    dest,
    // The line is white: this colors it.
    Paint()
      ..filterQuality = FilterQuality.medium
      ..colorFilter = ColorFilter.mode(color, BlendMode.modulate),
  );

  canvas
    ..save()
    ..clipRect(picture);
  // A dark edge all around, so that the line reads over bright pictures.
  final edge = max(1 / pixels, size / 18);
  final dark = const Color(0xFF000000).withValues(alpha: 0.45 * style.alpha);
  for (final by in [
    Offset(-edge, 0),
    Offset(edge, 0),
    Offset(0, -edge),
    Offset(0, edge),
    Offset(edge, edge),
  ]) {
    draw(at.shift(by), dark);
  }
  draw(at, Color(0xFF000000 | style.color).withValues(alpha: style.alpha));
  canvas.restore();
}

/// Where a line of [line]'s size goes in [picture].
@visibleForTesting
Rect visTitleRect(
  Rect picture,
  Size line,
  VisTitleStyle style, {
  required double margin,
}) {
  final (left, top) = visTitlePlace(
    style,
    pictureWidth: picture.width,
    pictureHeight: picture.height,
    width: line.width,
    height: line.height,
    margin: margin,
  );
  return picture.topLeft.translate(left, top) & line;
}

/// The title lines drawn lately, each rendered once in white. A preset can
/// change the color and place of its title every frame at no cost, and its
/// size among a few. (Laying out large text anew every frame also trips
/// Impeller's glyph cache.)
abstract final class _TitleCache {
  static const int _kept = 24;

  /// From the oldest to the one used last.
  static final Map<(String, int, int?), ui.Image> _lines = {};

  /// [title] with text [size] pixels high, at most [room] pixels wide, cut
  /// short when it is longer.
  static ui.Image line(String title, {required int size, required int room}) {
    // The whole line first, which serves any room it fits in.
    var key = (title, size, null as int?);
    var image = _lines.remove(key);
    if (image == null || image.width > room) {
      if (image != null) _lines[key] = image;
      key = (title, size, room);
      image = _lines.remove(key);
      if (image == null) {
        final (rendered, whole) = _render(title, size, room);
        image = rendered;
        if (whole) key = (title, size, null);
        _drop(_lines.remove(key));
      }
    }
    _lines[key] = image;
    while (_lines.length > _kept) {
      _drop(_lines.remove(_lines.keys.first));
    }
    return image;
  }

  /// The line may still be on screen this frame.
  static void _drop(ui.Image? image) {
    if (image != null) scheduleMicrotask(image.dispose);
  }

  /// The image of the line, and whether it holds the whole title.
  static (ui.Image, bool) _render(String title, int size, int room) {
    final painter = TextPainter(
      text: TextSpan(
        text: title,
        style: TextStyle(
          fontFamily: "Arial",
          // Where there is no Arial to draw with, as in a browser's canvas.
          fontFamilyFallback: const ["packages/amped_theme/Inter"],
          fontWeight: FontWeight.bold,
          fontSize: size.toDouble(),
          color: const Color(0xFFFFFFFF),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: "…",
    )..layout();
    final whole = painter.width <= room;
    if (!whole) painter.layout(maxWidth: room.toDouble());
    final width = max(1, min(room, painter.width.ceil()));
    final height = max(1, painter.height.ceil());
    final recorder = ui.PictureRecorder();
    painter
      ..paint(Canvas(recorder), Offset.zero)
      ..dispose();
    final picture = recorder.endRecording();
    final image = picture.toImageSync(width, height);
    picture.dispose();
    return (image, whole);
  }
}
