import "dart:math";
import "dart:typed_data";

/// Draws a preset's pictures into RGBA pixels (`0xAABBGGRR` words): the
/// previous picture warped and faded, then lines and dots.
class PresetCanvas {
  Uint32List _pixels = Uint32List(0);
  int width = 0;
  int height = 0;

  /// The picture drawn last, which the next one starts from.
  Uint32List _previous = Uint32List(0);
  int _previousWidth = 0;
  int _previousHeight = 0;

  /// The pixels shapes may still paint this frame.
  int _budget = 0;

  /// Whether this frame ran out of [paintFactor] and left drawing out.
  bool get overBudget => _budget < 0;

  /// Shapes may paint this many times the picture's pixels in a frame.
  static const int paintFactor = 8;

  void reset() {
    _previousWidth = 0;
    _previousHeight = 0;
  }

  /// Starts a picture in [pixels].
  void begin(Uint32List pixels, int width, int height) {
    _pixels = pixels;
    this.width = width;
    this.height = height;
    _budget = width * height * paintFactor;
  }

  /// Keeps the picture, as it is now, for the next frame.
  void keepPicture() {
    final length = width * height;
    if (_previous.length != length) _previous = Uint32List(length);
    _previous.setRange(0, length, _pixels);
    _previousWidth = width;
    _previousHeight = height;
  }

  /// `0xRRGGBB` as an opaque pixel.
  static int pixelOf(int rgb) =>
      0xff000000 | (rgb & 0xff) << 16 | (rgb & 0xff00) | rgb >> 16 & 0xff;

  void clear(int background) =>
      _pixels.fillRange(0, width * height, pixelOf(background));

  /// The previous picture at the current size, or null when there is none.
  Uint32List? _source(int background) {
    if (_previousWidth == 0) return null;
    if (_previousWidth == width && _previousHeight == height) return _previous;
    final scaled = Uint32List(width * height);
    for (var y = 0; y < height; y++) {
      final from = y * _previousHeight ~/ height * _previousWidth;
      for (var x = 0; x < width; x++) {
        scaled[y * width + x] = _previous[from + x * _previousWidth ~/ width];
      }
    }
    _previous = scaled;
    _previousWidth = width;
    _previousHeight = height;
    return scaled;
  }

  /// Starts from the previous picture, keeping [keep] (0..1) of how it
  /// differs from [background]. With [map], the picture is moved first:
  /// `map` holds, for each corner of a grid of [columns] by [rows] cells
  /// (row by row), the pixel position its color comes from, as x and y.
  /// Then each channel moves [step] (0..255) closer still.
  void feedback(
    int background,
    double keep, {
    int step = 0,
    Float64List? map,
    int columns = 0,
    int rows = 0,
  }) {
    final source = _source(background);
    if (source == null || keep <= 0) {
      clear(background);
      return;
    }
    final fill = pixelOf(background);
    if (map == null) {
      _pixels.setRange(0, width * height, source);
    } else {
      _warp(source, fill, map, columns, rows);
    }
    if (keep < 1 || step > 0) _fade(fill, keep, step);
  }

  /// Moves every channel toward the background's. Truncating toward zero
  /// takes it at least one step, so trails disappear completely.
  void _fade(int fill, double keep, int step) {
    Uint8List table(int goal) {
      final out = Uint8List(256);
      for (var v = 0; v < 256; v++) {
        var left = ((v - goal) * keep).truncate();
        if (left > 0) left = max(0, left - step);
        if (left < 0) left = min(0, left + step);
        out[v] = goal + left;
      }
      return out;
    }

    final red = table(fill & 0xff);
    final green = table(fill >> 8 & 0xff);
    final blue = table(fill >> 16 & 0xff);
    final pixels = _pixels;
    final length = width * height;
    for (var i = 0; i < length; i++) {
      final c = pixels[i];
      pixels[i] =
          0xff000000 |
          blue[c >> 16 & 0xff] << 16 |
          green[c >> 8 & 0xff] << 8 |
          red[c & 0xff];
    }
  }

  /// Replaces each pixel by the entry of [colors] (256 pixels) that its red
  /// channel points at.
  void applyPalette(Uint32List colors) {
    final pixels = _pixels;
    final length = width * height;
    for (var i = 0; i < length; i++) {
      pixels[i] = colors[pixels[i] & 0xff];
    }
  }

  /// Copies [source] through the grid of [map], interpolating between its
  /// corners and between the source's pixels.
  void _warp(
    Uint32List source,
    int fill,
    Float64List map,
    int columns,
    int rows,
  ) {
    final w = width, h = height;
    final pixels = _pixels;
    // In 1/256ths of a pixel: the furthest a sample may lie outside the
    // outer pixels' centers and still be in the picture.
    final rightmost = (w - 1) * 256, lowest = (h - 1) * 256;
    // The same limits for a place in 1/65536ths, before it is rounded to
    // 1/256ths. Compiled to JavaScript, shifts only keep 32 bits and make
    // negative numbers large positive ones, so a place is only shifted once
    // it is known to be small and not negative.
    const nearest = -128 * 256 - 128;
    final rightEnd = (rightmost + 129) * 256 - 128;
    final bottomEnd = (lowest + 129) * 256 - 128;
    final stride = (columns + 1) * 2;
    for (var row = 0; row < rows; row++) {
      final top = row * h ~/ rows, bottom = (row + 1) * h ~/ rows;
      final cellTop = row * h / rows, cellHeight = h / rows;
      for (var column = 0; column < columns; column++) {
        final left = column * w ~/ columns;
        final right = (column + 1) * w ~/ columns;
        final cellLeft = column * w / columns, cellWidth = w / columns;
        final a = row * stride + column * 2;
        final b = a + stride;
        for (var y = top; y < bottom; y++) {
          final ty = (y + 0.5 - cellTop) / cellHeight;
          final leftX = map[a] + (map[b] - map[a]) * ty;
          final leftY = map[a + 1] + (map[b + 1] - map[a + 1]) * ty;
          final rightX = map[a + 2] + (map[b + 2] - map[a + 2]) * ty;
          final rightY = map[a + 3] + (map[b + 3] - map[a + 3]) * ty;
          final stepX = (rightX - leftX) / cellWidth;
          final stepY = (rightY - leftY) / cellWidth;
          final offset = left + 0.5 - cellLeft;
          // Fixed point, with 16 bits below the pixel, measured between
          // pixel centers.
          var u = ((leftX + stepX * offset - 0.5) * 65536).round();
          var v = ((leftY + stepY * offset - 0.5) * 65536).round();
          final du = (stepX * 65536).round(), dv = (stepY * 65536).round();
          var at = y * w + left;
          for (var x = left; x < right; x++, at++, u += du, v += dv) {
            if (u < nearest || v < nearest || u >= rightEnd || v >= bottomEnd) {
              pixels[at] = fill;
              continue;
            }
            var sx = u < -128 ? 0 : (u + 128) >> 8;
            var sy = v < -128 ? 0 : (v + 128) >> 8;
            if (sx > rightmost) sx = rightmost;
            if (sy > lowest) sy = lowest;
            final fx = sx & 255, fy = sy & 255;
            final i = (sy >> 8) * w + (sx >> 8);
            final east = fx == 0 ? 0 : 1;
            final south = fy == 0 ? 0 : w;
            final c00 = source[i], c10 = source[i + east];
            final c01 = source[i + south], c11 = source[i + south + east];
            // Red and blue together, then green.
            final rbTop =
                (((c00 & 0xff00ff) * (256 - fx) +
                        (c10 & 0xff00ff) * fx +
                        0x800080) >>
                    8) &
                0xff00ff;
            final rbBottom =
                (((c01 & 0xff00ff) * (256 - fx) +
                        (c11 & 0xff00ff) * fx +
                        0x800080) >>
                    8) &
                0xff00ff;
            final rb =
                ((rbTop * (256 - fy) + rbBottom * fy + 0x800080) >> 8) &
                0xff00ff;
            final gTop =
                (((c00 & 0xff00) * (256 - fx) + (c10 & 0xff00) * fx + 0x8000) >>
                    8) &
                0xff00;
            final gBottom =
                (((c01 & 0xff00) * (256 - fx) + (c11 & 0xff00) * fx + 0x8000) >>
                    8) &
                0xff00;
            final g =
                ((gTop * (256 - fy) + gBottom * fy + 0x8000) >> 8) & 0xff00;
            pixels[at] = 0xff000000 | rb | g;
          }
        }
      }
    }
  }

  /// Blends [color] (a pixel) over the pixel at [index] with [alpha]
  /// (0..256), or adds it when [add].
  void _paint(int index, int color, int alpha, bool add) {
    final under = _pixels[index];
    if (add) {
      var r = (under & 0xff) + (((color & 0xff) * alpha) >> 8);
      var g = (under >> 8 & 0xff) + (((color >> 8 & 0xff) * alpha) >> 8);
      var b = (under >> 16 & 0xff) + (((color >> 16 & 0xff) * alpha) >> 8);
      if (r > 255) r = 255;
      if (g > 255) g = 255;
      if (b > 255) b = 255;
      _pixels[index] = 0xff000000 | b << 16 | g << 8 | r;
    } else if (alpha >= 256) {
      _pixels[index] = color;
    } else {
      final rest = 256 - alpha;
      final rb =
          (((color & 0xff00ff) * alpha + (under & 0xff00ff) * rest) >> 8) &
          0xff00ff;
      final g =
          (((color & 0xff00) * alpha + (under & 0xff00) * rest) >> 8) & 0xff00;
      _pixels[index] = 0xff000000 | rb | g;
    }
  }

  /// Blends [color] over the pixels that [mask] covers, [maskWidth] by
  /// [maskHeight] of them with their top left corner at ([left], [top]), as
  /// much as each is covered (0 to 255) times [alpha] (0..256). It doesn't
  /// count toward the shapes' pixels.
  void stamp(
    Uint8List mask,
    int maskWidth,
    int maskHeight, {
    required int left,
    required int top,
    required int color,
    required int alpha,
  }) {
    if (alpha <= 0) return;
    for (var y = max(0, -top); y < min(maskHeight, height - top); y++) {
      for (var x = max(0, -left); x < min(maskWidth, width - left); x++) {
        final covered = (mask[y * maskWidth + x] * alpha + 127) ~/ 255;
        if (covered > 0) {
          _paint((top + y) * width + left + x, color, covered, false);
        }
      }
    }
  }

  /// A line from ([x0], [y0]) to ([x1], [y1]) in pixels, [thickness] wide.
  /// The end is left to the next segment, so joints are painted once.
  void line(
    double x0,
    double y0,
    double x1,
    double y1, {
    required double thickness,
    required int color,
    required int alpha,
    required bool add,
  }) {
    if (_budget < 0 || alpha <= 0) return;
    final dx = x1 - x0, dy = y1 - y0;
    // Clip to the picture, grown by the line's width, so that a far-off
    // point doesn't make a long walk.
    var from = 0.0, to = 1.0;
    bool clip(double p, double q) {
      if (p == 0) return q >= 0;
      final t = q / p;
      if (p < 0) {
        if (t > from) from = t;
      } else if (t < to) {
        to = t;
      }
      return from <= to;
    }

    final margin = thickness + 1;
    if (!clip(-dx, x0 + margin) ||
        !clip(dx, width + margin - x0) ||
        !clip(-dy, y0 + margin) ||
        !clip(dy, height + margin - y0)) {
      return;
    }
    final ax = x0 + dx * from, ay = y0 + dy * from;
    final bx = x0 + dx * to, by = y0 + dy * to;
    final steep = (by - ay).abs() > (bx - ax).abs();
    // Along the longer axis, painting a run across it at each step.
    final start = steep ? ay : ax, stop = steep ? by : bx;
    final across = steep ? ax : ay;
    final along = stop - start;
    if (along.isNaN || along == 0) return;
    final slope = (steep ? bx - ax : by - ay) / along;
    final run = max(1, (thickness * sqrt(1 + slope * slope)).round());
    final limit = steep ? height : width;
    final crossLimit = steep ? width : height;
    // The pixels whose centers lie in [start, stop).
    var first = ((along > 0 ? start : stop) - 0.5).ceil();
    var last = ((along > 0 ? stop : start) - 0.5).ceil() - 1;
    if (first < 0) first = 0;
    if (last >= limit) last = limit - 1;
    for (var i = first; i <= last; i++) {
      final center = across + (i + 0.5 - start) * slope;
      var j = (center - run / 2).round();
      var end = j + run;
      if (j < 0) j = 0;
      if (end > crossLimit) end = crossLimit;
      if (end <= j) continue;
      _budget -= end - j;
      if (_budget < 0) return;
      for (; j < end; j++) {
        _paint(steep ? i * width + j : j * width + i, color, alpha, add);
      }
    }
  }

  /// A round dot at ([x], [y]), [diameter] pixels across.
  void dot(
    double x,
    double y, {
    required double diameter,
    required int color,
    required int alpha,
    required bool add,
  }) {
    if (_budget < 0 || alpha <= 0) return;
    final radius = diameter / 2;
    if (x < -radius ||
        y < -radius ||
        x > width + radius ||
        y > height + radius) {
      return;
    }
    if (diameter <= 1.5) {
      final px = x.floor(), py = y.floor();
      if (px < 0 || py < 0 || px >= width || py >= height) return;
      if (--_budget < 0) return;
      _paint(py * width + px, color, alpha, add);
      return;
    }
    final top = max(0, (y - radius).floor());
    final bottom = min(height - 1, (y + radius).ceil());
    for (var py = top; py <= bottom; py++) {
      final fromCenter = py + 0.5 - y;
      final square = radius * radius - fromCenter * fromCenter;
      if (square < 0) continue;
      final half = sqrt(square);
      final first = max(0, (x - half - 0.5).ceil());
      final last = min(width - 1, (x + half - 0.5).floor());
      if (last < first) continue;
      _budget -= last - first + 1;
      if (_budget < 0) return;
      for (var px = first; px <= last; px++) {
        _paint(py * width + px, color, alpha, add);
      }
    }
  }
}
