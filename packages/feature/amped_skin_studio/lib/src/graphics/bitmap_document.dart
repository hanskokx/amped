import "dart:math";
import "dart:typed_data";

import "package:image/image.dart" as img;

import "edited_file.dart";

/// A rectangle of pixels, in pixels of the bitmap.
class PixelRect {
  const PixelRect(this.left, this.top, this.width, this.height);

  /// The rectangle whose corners are the two pixels, both included.
  factory PixelRect.between(int x1, int y1, int x2, int y2) => PixelRect(
    min(x1, x2),
    min(y1, y2),
    (x1 - x2).abs() + 1,
    (y1 - y2).abs() + 1,
  );

  final int left;
  final int top;
  final int width;
  final int height;

  @override
  bool operator ==(Object other) =>
      other is PixelRect &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(left, top, width, height);
}

/// Pixels cut out of a bitmap, to be pasted again.
class PixelPatch {
  const PixelPatch(this.width, this.height, this.pixels);

  final int width;
  final int height;
  final Uint32List pixels;
}

/// A skin's bitmap as pixels that can be drawn on, with undo and redo.
///
/// A pixel is `0xAARRGGBB`. A `.bmp` has no transparency, so its pixels are
/// always opaque; a `.png` keeps its alpha. Changes are grouped into steps:
/// [beginStep] starts one, and all that is drawn until the next is undone at
/// once.
class BitmapDocument implements EditedFile {
  BitmapDocument._(this.width, this.height, this._pixels, this.isPng);

  /// A bitmap of [width] by [height] pixels of [color].
  factory BitmapDocument.filled(
    int width,
    int height,
    int color, {
    bool isPng = false,
  }) => BitmapDocument._(
    width,
    height,
    Uint32List(width * height)..fillRange(0, width * height, color),
    isPng,
  );

  /// A picture of straight RGBA bytes, four a pixel, that keeps its alpha.
  factory BitmapDocument.fromRgba(int width, int height, Uint8List rgba) =>
      BitmapDocument._(
        width,
        height,
        Uint32List.fromList([
          for (var i = 0; i < width * height * 4; i += 4)
            (rgba[i + 3] << 24) |
                (rgba[i] << 16) |
                (rgba[i + 1] << 8) |
                rgba[i + 2],
        ]),
        true,
      );

  /// The pixels as straight RGBA bytes, four a pixel.
  Uint8List toRgba() {
    final out = Uint8List(width * height * 4);
    for (var i = 0; i < _pixels.length; i++) {
      final c = _pixels[i];
      out[i * 4] = (c >> 16) & 0xFF;
      out[i * 4 + 1] = (c >> 8) & 0xFF;
      out[i * 4 + 2] = c & 0xFF;
      out[i * 4 + 3] = (c >> 24) & 0xFF;
    }
    return out;
  }

  /// A separate copy of the picture, with no steps to undo.
  BitmapDocument clone() => BitmapDocument._(
    width,
    height,
    Uint32List.fromList(_pixels),
    isPng,
  );

  /// How many steps can be undone.
  static const int undoLimit = 100;

  /// Larger bitmaps are not edited; no skin bitmap comes near this.
  static const int maxPixels = 4096 * 4096;

  final int width;
  final int height;

  /// Whether the file is a `.png`, which keeps transparency.
  final bool isPng;

  Uint32List _pixels;
  final List<Uint32List> _undo = [];
  final List<Uint32List> _redo = [];

  /// Changes whenever the pixels do, so a view can tell.
  int get revision => _revision;
  int _revision = 0;

  /// The bitmap in [bytes], a `.bmp` or a `.png` by [path]; null for another
  /// kind of file or one that cannot be read.
  static BitmapDocument? decode(String path, Uint8List bytes) {
    final lower = path.toLowerCase();
    final png = lower.endsWith(".png");
    if (!png && !lower.endsWith(".bmp")) return null;
    try {
      final image = png ? img.decodePng(bytes) : img.decodeBmp(bytes);
      if (image == null || image.width * image.height > maxPixels) return null;
      final rgba = image.convert(format: img.Format.uint8, numChannels: 4);
      final pixels = Uint32List(image.width * image.height);
      var i = 0;
      for (final p in rgba) {
        final alpha = png ? p.a.toInt() : 0xFF;
        pixels[i++] =
            (alpha << 24) |
            (p.r.toInt() << 16) |
            (p.g.toInt() << 8) |
            p.b.toInt();
      }
      return BitmapDocument._(image.width, image.height, pixels, png);
    } on Object {
      // The decoder throws on a damaged file.
      return null;
    }
  }

  @override
  /// The file's bytes: a 24-bit `.bmp`, or a `.png` with its transparency.
  Uint8List encode() {
    final image = img.Image(
      width: width,
      height: height,
      numChannels: isPng ? 4 : 3,
    );
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final c = _pixels[y * width + x];
        image.setPixelRgba(
          x,
          y,
          (c >> 16) & 0xFF,
          (c >> 8) & 0xFF,
          c & 0xFF,
          (c >> 24) & 0xFF,
        );
      }
    }
    return isPng ? img.encodePng(image) : img.encodeBmp(image);
  }

  bool contains(int x, int y) => x >= 0 && y >= 0 && x < width && y < height;

  int pixel(int x, int y) => _pixels[y * width + x];

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// Starts a step that [undo] takes back as one.
  void beginStep() {
    _undo.add(Uint32List.fromList(_pixels));
    if (_undo.length > undoLimit) _undo.removeAt(0);
    _redo.clear();
  }

  /// Takes the pixels back to how the step under way began, to draw its
  /// shape again as the pointer moves.
  void revertStep() {
    if (_undo.isEmpty) return;
    _pixels = Uint32List.fromList(_undo.last);
    _revision++;
  }

  /// Colors the outline of the rectangle with the two pixels as corners.
  void rectangle(int x1, int y1, int x2, int y2, int color) {
    line(x1, y1, x2, y1, color);
    line(x2, y1, x2, y2, color);
    line(x2, y2, x1, y2, color);
    line(x1, y2, x1, y1, color);
  }

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(_pixels);
    _pixels = _undo.removeLast();
    _revision++;
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(_pixels);
    _pixels = _redo.removeLast();
    _revision++;
  }

  // A bitmap without alpha takes every color as opaque.
  int _stored(int color) => isPng ? color : color | 0xFF000000;

  /// Colors the pixel; outside the bitmap it does nothing.
  void setPixel(int x, int y, int color) {
    if (!contains(x, y)) return;
    _pixels[y * width + x] = _stored(color);
    _revision++;
  }

  /// Colors a straight line of pixels from one to the other, both included.
  void line(int x1, int y1, int x2, int y2, int color) {
    final dx = (x2 - x1).abs();
    final dy = -(y2 - y1).abs();
    final sx = x1 < x2 ? 1 : -1;
    final sy = y1 < y2 ? 1 : -1;
    var error = dx + dy;
    var x = x1;
    var y = y1;
    while (true) {
      setPixel(x, y, color);
      if (x == x2 && y == y2) return;
      final twice = 2 * error;
      if (twice >= dy) {
        error += dy;
        x += sx;
      }
      if (twice <= dx) {
        error += dx;
        y += sy;
      }
    }
  }

  /// Colors the area of one color around the pixel (side by side, not
  /// diagonally).
  void fill(int x, int y, int color) {
    if (!contains(x, y)) return;
    final from = pixel(x, y);
    final to = _stored(color);
    if (from == to) return;
    final open = <int>[y * width + x];
    _pixels[open.first] = to;
    while (open.isNotEmpty) {
      final at = open.removeLast();
      final px = at % width;
      for (final next in [
        if (px > 0) at - 1,
        if (px < width - 1) at + 1,
        if (at >= width) at - width,
        if (at + width < _pixels.length) at + width,
      ]) {
        if (_pixels[next] == from) {
          _pixels[next] = to;
          open.add(next);
        }
      }
    }
    _revision++;
  }

  /// The pixels of [rect] that are inside the bitmap; null when none are.
  PixelPatch? copy(PixelRect rect) {
    final left = max(0, rect.left);
    final top = max(0, rect.top);
    final right = min(width, rect.left + rect.width);
    final bottom = min(height, rect.top + rect.height);
    if (right <= left || bottom <= top) return null;
    final w = right - left;
    final out = Uint32List(w * (bottom - top));
    for (var y = top; y < bottom; y++) {
      out.setRange(
        (y - top) * w,
        (y - top + 1) * w,
        _pixels,
        y * width + left,
      );
    }
    return PixelPatch(w, bottom - top, out);
  }

  /// Lays [patch] with its top left corner at the pixel; what hangs over the
  /// edge is left out.
  void paste(PixelPatch patch, int x, int y) {
    for (var py = 0; py < patch.height; py++) {
      for (var px = 0; px < patch.width; px++) {
        setPixel(x + px, y + py, patch.pixels[py * patch.width + px]);
      }
    }
  }

  /// The colors used most, the most used first.
  List<int> palette([int limit = 24]) {
    final counts = <int, int>{};
    for (final c in _pixels) {
      counts[c] = (counts[c] ?? 0) + 1;
    }
    final colors = counts.keys.toList()
      ..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        return byCount != 0 ? byCount : a.compareTo(b);
      });
    return colors.take(limit).toList();
  }
}
