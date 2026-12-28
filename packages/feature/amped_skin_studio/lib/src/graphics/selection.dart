import "dart:math";
import "dart:typed_data";

import "bitmap_document.dart";

/// The pixels picked on a picture, of any shape, each as far as it is covered:
/// from 0, not at all, to 255, wholly.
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

  /// The pixels [mask] covers, row by row.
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
        for (var x = 0; x < width; x++) picked(x, y) ? 255 : 0,
    ]),
  );

  final int width;
  final int height;
  final Uint8List mask;

  /// Every pixel as far as it was not picked; null when all of them were.
  PixelSelection? get inverted =>
      _orNone(Uint8List.fromList([for (final v in mask) 255 - v]));

  /// The smallest rectangle holding every pixel picked at all; null when none
  /// is.
  final PixelRect? bounds;

  /// How far the pixel is picked.
  int coverage(int x, int y) =>
      x < 0 || y < 0 || x >= width || y >= height ? 0 : mask[y * width + x];

  /// Whether the pixel is at least half picked, which is where the outline
  /// runs.
  bool contains(int x, int y) => coverage(x, y) >= 128;

  /// This with the pixels of [other] too; with [remove], without them; with
  /// [intersect], only those both pick. Null when nothing is left.
  PixelSelection? combine(
    PixelSelection other, {
    bool remove = false,
    bool intersect = false,
  }) => _orNone(
    Uint8List.fromList([
      for (var i = 0; i < mask.length; i++)
        intersect
            ? min(mask[i], other.mask[i])
            : remove
            ? min(mask[i], 255 - other.mask[i])
            : max(mask[i], other.mask[i]),
    ]),
  );

  /// This with its edge softened over [radius] pixels to either side.
  PixelSelection? feathered(double radius) =>
      _orNone(featherValues(mask, width, height, radius));

  PixelSelection? _orNone(Uint8List mask) {
    final out = PixelSelection._(width, height, mask);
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

/// [values], a gray for each pixel of a picture [width] by [height], blurred
/// over [radius] pixels as three passes of a box, which comes close to a
/// Gaussian. What is past the picture's edge counts as the pixel at the edge.
Uint8List featherValues(
  Uint8List values,
  int width,
  int height,
  double radius,
) {
  if (radius <= 0) return Uint8List.fromList(values);
  // The box whose three passes spread as far as a Gaussian of this radius.
  final box = max(1, ((sqrt(4 * radius * radius + 1) - 1) / 2).round());
  var from = Float64List.fromList([for (final v in values) v.toDouble()]);
  var to = Float64List(values.length);
  void pass(int lines, int length, int step, int stride) {
    final span = box * 2 + 1;
    for (var line = 0; line < lines; line++) {
      final first = line * stride;
      double at(int i) => from[first + i.clamp(0, length - 1) * step];
      var sum = 0.0;
      for (var i = -box; i <= box; i++) {
        sum += at(i);
      }
      for (var i = 0; i < length; i++) {
        to[first + i * step] = sum / span;
        sum += at(i + box + 1) - at(i - box);
      }
    }
    (from, to) = (to, from);
  }

  for (var times = 0; times < 3; times++) {
    pass(height, width, 1, width);
    pass(width, height, width, 1);
  }
  return Uint8List.fromList([for (final v in from) v.round()]);
}
