import "dart:math";
import "dart:typed_data";

import "bitmap_document.dart";

/// The pixels picked on a picture, of any shape.
class PixelSelection {
  PixelSelection._(this.width, this.height, this.mask)
    : bounds = _boundsOf(width, height, mask);

  /// The pixels of [rect] that are on a picture of [width] by [height].
  factory PixelSelection.rect(int width, int height, PixelRect rect) =>
      PixelSelection._where(
        width,
        height,
        (x, y) =>
            x >= rect.left &&
            x < rect.left + rect.width &&
            y >= rect.top &&
            y < rect.top + rect.height,
      );

  /// The pixels of the ellipse that fills [rect].
  factory PixelSelection.ellipse(int width, int height, PixelRect rect) =>
      PixelSelection._where(width, height, (x, y) {
        final dx = (x + 0.5 - rect.left) / rect.width * 2 - 1;
        final dy = (y + 0.5 - rect.top) / rect.height * 2 - 1;
        return dx * dx + dy * dy <= 1;
      });

  /// The pixels inside the line drawn through [points] and closed, and those
  /// it was drawn through.
  factory PixelSelection.lasso(
    int width,
    int height,
    List<(int, int)> points,
  ) {
    final drawn = {for (final (x, y) in points) y * width + x};
    return PixelSelection._where(width, height, (x, y) {
      if (drawn.contains(y * width + x)) return true;
      var inside = false;
      for (var i = 0, j = points.length - 1; i < points.length; j = i++) {
        final (ax, ay) = points[i];
        final (bx, by) = points[j];
        if ((ay > y) != (by > y) && x < (bx - ax) * (y - ay) / (by - ay) + ax) {
          inside = !inside;
        }
      }
      return inside;
    });
  }

  /// The pixels [mask] marks, row by row.
  factory PixelSelection.masked(int width, int height, Uint8List mask) =>
      PixelSelection._(width, height, mask);

  factory PixelSelection._where(
    int width,
    int height,
    bool Function(int x, int y) picked,
  ) => PixelSelection._(
    width,
    height,
    Uint8List.fromList([
      for (var y = 0; y < height; y++)
        for (var x = 0; x < width; x++) picked(x, y) ? 1 : 0,
    ]),
  );

  final int width;
  final int height;
  final Uint8List mask;

  /// Every pixel that is not picked; null when all of them were.
  PixelSelection? get inverted {
    final out = PixelSelection._(
      width,
      height,
      Uint8List.fromList([for (final v in mask) v == 0 ? 1 : 0]),
    );
    return out.bounds == null ? null : out;
  }

  /// The smallest rectangle holding every picked pixel; null when none is.
  final PixelRect? bounds;

  bool contains(int x, int y) =>
      x >= 0 && y >= 0 && x < width && y < height && mask[y * width + x] != 0;

  /// This with the pixels of [other] too, or, [remove], without them. Null
  /// when nothing is left.
  PixelSelection? combine(PixelSelection other, {bool remove = false}) {
    final out = PixelSelection._(
      width,
      height,
      Uint8List.fromList([
        for (var i = 0; i < mask.length; i++)
          remove
              ? (other.mask[i] != 0 ? 0 : mask[i])
              : max(mask[i], other.mask[i]),
      ]),
    );
    return out.bounds == null ? null : out;
  }

  static PixelRect? _boundsOf(int width, int height, Uint8List mask) {
    var left = width, top = height, right = -1, bottom = -1;
    for (var i = 0; i < mask.length; i++) {
      if (mask[i] == 0) continue;
      final x = i % width, y = i ~/ width;
      left = min(left, x);
      top = min(top, y);
      right = max(right, x);
      bottom = max(bottom, y);
    }
    return right < 0 ? null : PixelRect.between(left, top, right, bottom);
  }
}
