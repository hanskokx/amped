import "dart:async";
import "dart:typed_data";
import "dart:ui" as ui;

import "bmp_decoder.dart";
import "classic_skin_data.dart";

/// The popup columns of `pledit.bmp` (ADD, REM, SEL, MISC, LIST): the x of the
/// normal sprites, the x of the 3 px decoration bar and the option count. The
/// pressed sprites sit 23 px right of the normal ones.
const List<(int, int, int)> _columns = [
  (0, 48, 3),
  (54, 100, 4),
  (104, 150, 3),
  (154, 200, 3),
  (204, 250, 3),
];

/// Draws [base]'s popup columns, in the skin's [colors], over the ones [sheet]
/// left as a flat fill, which would open as blank blocks. Some skins never
/// drew them: the players they were made for open ordinary menus there. [own]
/// is [sheet]'s pixels.
///
/// A button's face takes the list's text color, or the current track's when
/// highlighted, and its lettering the list's background.
Future<ui.Image> fillBlankPopups({
  required ui.Image sheet,
  required BmpImage own,
  required ui.Image base,
  required PlEditConfig colors,
}) async {
  final blank = [
    for (final column in _columns)
      if (_isBlank(own, column)) column,
  ];
  if (blank.isEmpty) return sheet;
  final source = (await base.toByteData())!;
  final out = Uint8List.fromList(own.rgba);

  void paint(int left, int top, int width, int height, ui.Color face) {
    if (left + width > base.width || top + height > base.height) return;
    int at(int x, int y) => (y * base.width + x) * 4;
    final counts = <int, int>{};
    for (var y = top; y < top + height; y++) {
      for (var x = left; x < left + width; x++) {
        final light = _lightness(source, at(x, y));
        counts[light] = (counts[light] ?? 0) + 1;
      }
    }
    // The base sprite's most common shade is its face.
    final faceLight = counts.entries
        .reduce((a, b) => a.value >= b.value ? a : b)
        .key;
    for (var y = top; y < top + height; y++) {
      for (var x = left; x < left + width; x++) {
        final light = _lightness(source, at(x, y));
        // Darker than the face shades towards the lettering, lighter (the
        // bevel) towards white.
        final color = light <= faceLight
            ? ui.Color.lerp(
                colors.normalBg.withValues(alpha: 1),
                face,
                faceLight == 0 ? 1 : light / faceLight,
              )!
            : ui.Color.lerp(
                face,
                const ui.Color(0xFFFFFFFF),
                (light - faceLight) / (255 - faceLight) / 2,
              )!;
        final argb = color.toARGB32();
        out.setAll((y * own.width + x) * 4, [
          (argb >> 16) & 0xFF,
          (argb >> 8) & 0xFF,
          argb & 0xFF,
          0xFF,
        ]);
      }
    }
  }

  for (final (x, bar, count) in blank) {
    for (var row = 0; row < count; row++) {
      final top = 111 + 19 * row;
      paint(x, top, 22, 18, colors.normal);
      paint(x + 23, top, 22, 18, colors.current);
    }
    paint(bar, 111, 3, _height(count), colors.normal);
  }

  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    out,
    own.width,
    own.height,
    ui.PixelFormat.rgba8888,
    done.complete,
  );
  return done.future;
}

/// The perceived lightness, 0 to 255, of the RGBA pixel at byte [at].
int _lightness(ByteData rgba, int at) =>
    (rgba.getUint8(at) * 299 +
        rgba.getUint8(at + 1) * 587 +
        rgba.getUint8(at + 2) * 114) ~/
    1000;

/// The rows of a column of [count] options: 18 px sprites, 19 px apart.
int _height(int count) => 19 * count - 1;

/// Whether every option of [column], normal and pressed, is one same color.
bool _isBlank(BmpImage image, (int, int, int) column) {
  final (x, bar, count) = column;
  final bottom = 111 + _height(count);
  if (image.width < bar + 3 || image.height < bottom) return false;
  final first = _pixel(image, x, 111);
  for (var y = 111; y < bottom; y++) {
    // The line between two options is no part of either.
    if ((y - 111) % 19 == 18) continue;
    for (final left in [x, x + 23]) {
      for (var dx = 0; dx < 22; dx++) {
        if (_pixel(image, left + dx, y) != first) return false;
      }
    }
  }
  return true;
}

int _pixel(BmpImage image, int x, int y) =>
    image.rgba.buffer.asByteData().getUint32(
      image.rgba.offsetInBytes + (y * image.width + x) * 4,
    );
