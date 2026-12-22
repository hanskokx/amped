import "dart:math";
import "dart:typed_data";

import "package:amped_classic_skin/amped_classic_skin.dart" show decodeBmp;
import "package:amped_skin_project/amped_skin_project.dart";
import "package:flutter/foundation.dart";
import "package:image/image.dart" as img;

import "edited_file.dart";
import "paint_state.dart";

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

/// One layer of a [BitmapDocument].
@immutable
class BitmapLayer {
  const BitmapLayer(
    this.pixels, {
    this.name = "",
    this.visible = true,
    this.opacity = 1,
  });

  final Uint32List pixels;

  /// Empty for a layer the person has not named.
  final String name;
  final bool visible;
  final double opacity;

  BitmapLayer copyWith({
    Uint32List? pixels,
    bool? visible,
    double? opacity,
  }) => BitmapLayer(
    pixels ?? this.pixels,
    name: name,
    visible: visible ?? this.visible,
    opacity: opacity ?? this.opacity,
  );
}

/// A skin's bitmap as pixels that can be drawn on, with undo and redo.
///
/// A pixel is `0xAARRGGBB`. A `.bmp` has no transparency, so its pixels are
/// always opaque; a `.png` keeps its alpha. Changes are grouped into steps:
/// [beginStep] starts one, and all that is drawn until the next is undone at
/// once.
///
/// The picture can have layers, drawn over each other from the first up.
/// Drawing changes the [active] one; [pixel] and [encode] give what is seen.
class BitmapDocument implements EditedFile {
  BitmapDocument._(this.width, this.height, Uint32List pixels, this.isPng)
    : _layers = [BitmapLayer(pixels)];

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
  Uint8List toRgba() => _rgba(_composite);

  Uint8List _rgba(Uint32List pixels) {
    final out = Uint8List(width * height * 4);
    for (var i = 0; i < pixels.length; i++) {
      final c = pixels[i];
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
    Uint32List.fromList(_composite),
    isPng,
  );

  /// A separate copy with its layers, with no steps to undo.
  BitmapDocument duplicate() =>
      BitmapDocument._(width, height, _layers.first.pixels, isPng)
        // The lists are never changed in place, so the copy may share them.
        .._layers = List.of(_layers)
        .._active = _active;

  /// How many steps can be undone.
  static const int undoLimit = 100;

  /// Larger bitmaps are not edited; no skin bitmap comes near this.
  static const int maxPixels = 4096 * 4096;

  final int width;
  final int height;

  /// Whether the file is a `.png`, which keeps transparency.
  final bool isPng;

  // Never changed in place: a step copies the list and the pixels it draws on,
  // so the steps before keep theirs.
  List<BitmapLayer> _layers;
  int _active = 0;
  final List<(List<BitmapLayer>, int)> _undo = [];
  final List<(List<BitmapLayer>, int)> _redo = [];

  Uint32List get _pixels => _layers[_active].pixels;

  /// The layers, the bottom one first.
  List<BitmapLayer> get layers => List.unmodifiable(_layers);

  /// The layer drawn on.
  int get active => _active;

  set active(int index) {
    if (index >= 0 && index < _layers.length) _active = index;
  }

  /// Whether there is more here than the flat picture.
  bool get layered =>
      _layers.length > 1 || !_layers[0].visible || _layers[0].opacity < 1;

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
      // Skins' bitmaps are often run-length encoded, which only the player's
      // own decoder reads.
      if (!png) {
        final size = imageSizeOf(bytes);
        if (size == null || size.$1 * size.$2 > maxPixels) return null;
        final bmp = decodeBmp(bytes);
        return BitmapDocument._(
          bmp.width,
          bmp.height,
          _argb(bmp.rgba, opaque: true),
          false,
        );
      }
      final image = img.decodePng(bytes);
      if (image == null || image.width * image.height > maxPixels) return null;
      final rgba = image.convert(format: img.Format.uint8, numChannels: 4);
      return BitmapDocument._(
        image.width,
        image.height,
        _argb(rgba.getBytes(order: img.ChannelOrder.rgba), opaque: false),
        true,
      );
    } on Object {
      // The decoder throws on a damaged file.
      return null;
    }
  }

  static Uint32List _argb(Uint8List rgba, {required bool opaque}) {
    final pixels = Uint32List(rgba.length ~/ 4);
    for (var i = 0; i < pixels.length; i++) {
      final at = i * 4;
      pixels[i] =
          ((opaque ? 0xFF : rgba[at + 3]) << 24) |
          (rgba[at] << 16) |
          (rgba[at + 1] << 8) |
          rgba[at + 2];
    }
    return pixels;
  }

  @override
  /// The file's bytes: a plain 24-bit `.bmp`, which every player reads, or a
  /// `.png` with its transparency.
  Uint8List encode() {
    final image = img.Image(
      width: width,
      height: height,
      numChannels: isPng ? 4 : 3,
    );
    final pixels = _composite;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final c = pixels[y * width + x];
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
    return isPng ? img.encodePng(image) : _bmp(image);
  }

  static Uint8List _bmp(img.Image image) {
    final stride = (image.width * 3 + 3) & ~3;
    final size = 54 + stride * image.height;
    final bytes = Uint8List(size);
    ByteData.sublistView(bytes)
      ..setUint8(0, 0x42)
      ..setUint8(1, 0x4D)
      ..setUint32(2, size, Endian.little)
      ..setUint32(10, 54, Endian.little)
      ..setUint32(14, 40, Endian.little)
      ..setInt32(18, image.width, Endian.little)
      ..setInt32(22, image.height, Endian.little)
      ..setUint16(26, 1, Endian.little)
      ..setUint16(28, 24, Endian.little)
      ..setUint32(34, stride * image.height, Endian.little);
    for (final p in image) {
      // Rows go from the bottom up.
      final at = 54 + (image.height - 1 - p.y) * stride + p.x * 3;
      bytes[at] = p.b.toInt();
      bytes[at + 1] = p.g.toInt();
      bytes[at + 2] = p.r.toInt();
    }
    return bytes;
  }

  bool contains(int x, int y) => x >= 0 && y >= 0 && x < width && y < height;

  int pixel(int x, int y) => _composite[y * width + x];

  Uint32List? _seen;
  int _seenAt = -1;

  // What is seen: the layers over each other. A bitmap without transparency
  // shows black where nothing covers it.
  Uint32List get _composite {
    final bottom = _layers.first;
    if (!layered) return bottom.pixels;
    if (_seenAt == _revision && _seen != null) return _seen!;
    final out = Uint32List(width * height);
    for (final layer in _layers) {
      if (!layer.visible) continue;
      for (var i = 0; i < out.length; i++) {
        out[i] = _over(layer.pixels[i], layer.opacity, out[i]);
      }
    }
    if (!isPng) {
      for (var i = 0; i < out.length; i++) {
        out[i] = _over(out[i], 1, 0xFF000000);
      }
    }
    _seenAt = _revision;
    return _seen = out;
  }

  static int _over(int top, double opacity, int under) {
    final a = (top >>> 24) / 255 * opacity;
    if (a == 0) return under;
    if (a == 1) return top;
    final b = (under >>> 24) / 255 * (1 - a);
    final alpha = a + b;
    int mix(int shift) =>
        ((((top >> shift) & 0xFF) * a + ((under >> shift) & 0xFF) * b) / alpha)
            .round();
    return ((alpha * 255).round() << 24) |
        (mix(16) << 16) |
        (mix(8) << 8) |
        mix(0);
  }

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// Starts a step that [undo] takes back as one.
  void beginStep() {
    _remember();
    _own();
  }

  void _remember() {
    _undo.add((_layers, _active));
    if (_undo.length > undoLimit) _undo.removeAt(0);
    _redo.clear();
  }

  // Gives the active layer pixels of its own to draw on.
  void _own() {
    _layers = [..._layers];
    _layers[_active] = _layers[_active].copyWith(
      pixels: Uint32List.fromList(_pixels),
    );
  }

  /// Takes the pixels back to how the step under way began, to draw its
  /// shape again as the pointer moves.
  void revertStep() {
    if (_undo.isEmpty) return;
    final (layers, active) = _undo.last;
    _layers = layers;
    _active = active;
    _own();
    _revision++;
  }

  /// Colors the [kind] of shape in the box with the two pixels as corners,
  /// its outline or, [filled], all of it.
  void shape(
    ShapeKind kind,
    int x1,
    int y1,
    int x2,
    int y2,
    int color, {
    bool filled = false,
  }) {
    final box = PixelRect.between(x1, y1, x2, y2);
    bool inside(int x, int y) =>
        x >= 0 &&
        y >= 0 &&
        x < box.width &&
        y < box.height &&
        _inShape(kind, x + 0.5, y + 0.5, box.width, box.height);
    for (var y = 0; y < box.height; y++) {
      for (var x = 0; x < box.width; x++) {
        if (!inside(x, y)) continue;
        if (filled ||
            !inside(x - 1, y) ||
            !inside(x + 1, y) ||
            !inside(x, y - 1) ||
            !inside(x, y + 1)) {
          setPixel(box.left + x, box.top + y, color);
        }
      }
    }
  }

  // Whether the point is in the shape that fills a box of this size.
  static bool _inShape(ShapeKind kind, double x, double y, int w, int h) {
    final dx = (x - w / 2).abs() / (w / 2);
    final dy = (y - h / 2).abs() / (h / 2);
    switch (kind) {
      case ShapeKind.rectangle:
        return true;
      case ShapeKind.roundedRectangle:
        final r = min(w, h) / 4;
        final cx = x.clamp(r, w - r);
        final cy = y.clamp(r, h - r);
        return (x - cx) * (x - cx) + (y - cy) * (y - cy) <= r * r + 0.25;
      case ShapeKind.ellipse:
        return dx * dx + dy * dy <= 1;
      case ShapeKind.triangle:
        return (x - w / 2).abs() <= max(0.5, y / h * w / 2);
      case ShapeKind.hexagon:
        return dx <= 1 - dy / 2;
    }
  }

  void undo() => _step(_undo, _redo);

  void redo() => _step(_redo, _undo);

  void _step(
    List<(List<BitmapLayer>, int)> from,
    List<(List<BitmapLayer>, int)> to,
  ) {
    if (from.isEmpty) return;
    to.add((_layers, _active));
    final (layers, active) = from.removeLast();
    _layers = layers;
    _active = active;
    _revision++;
  }

  // Changes the layers as one step.
  void _restack(void Function(List<BitmapLayer> layers) change) {
    _remember();
    _layers = [..._layers];
    change(_layers);
    _revision++;
  }

  /// Puts a clear layer above the active one, and draws on it from now on.
  void addLayer(String name) => _restack(
    (layers) => layers.insert(
      ++_active,
      BitmapLayer(Uint32List(width * height), name: name),
    ),
  );

  /// Moves the layer at [from] to be at [to], and draws on it.
  void moveLayerTo(int from, int to) {
    if (from == to ||
        from < 0 ||
        from >= _layers.length ||
        to < 0 ||
        to >= _layers.length) {
      return;
    }
    _restack((layers) {
      layers.insert(to, layers.removeAt(from));
      _active = to;
    });
  }

  /// Takes the active layer out; the last one stays.
  void removeLayer() {
    if (_layers.length < 2) return;
    _restack((layers) {
      layers.removeAt(_active);
      if (_active == layers.length) _active--;
    });
  }

  /// Moves the active layer up (1) or down (-1).
  void moveLayer(int by) {
    final to = _active + by;
    if (to < 0 || to >= _layers.length) return;
    _restack((layers) {
      layers.insert(to, layers.removeAt(_active));
      _active = to;
    });
  }

  void showLayer(int index, {required bool visible}) => _restack(
    (layers) => layers[index] = layers[index].copyWith(visible: visible),
  );

  void setOpacity(double opacity) => _restack(
    (layers) => layers[_active] = layers[_active].copyWith(
      opacity: opacity.clamp(0, 1),
    ),
  );

  /// The layers as a project file keeps them.
  List<SkinLayer> saveLayers() => [
    for (final layer in _layers)
      SkinLayer(
        name: layer.name,
        visible: layer.visible,
        opacity: layer.opacity,
        png: img.encodePng(
          img.Image.fromBytes(
            width: width,
            height: height,
            bytes: _rgba(layer.pixels).buffer,
            numChannels: 4,
          ),
        ),
      ),
  ];

  /// Puts the layers of a project file in place of the flat picture, with
  /// nothing to undo. False, changing nothing, when one is not a picture of
  /// this size.
  bool loadLayers(List<SkinLayer> saved) {
    final loaded = <BitmapLayer>[];
    for (final layer in saved) {
      final one = BitmapDocument.decode("layer.png", layer.png);
      if (one == null || one.width != width || one.height != height) {
        return false;
      }
      loaded.add(
        BitmapLayer(
          one._pixels,
          name: layer.name,
          visible: layer.visible,
          opacity: layer.opacity,
        ),
      );
    }
    if (loaded.isEmpty) return false;
    _layers = loaded;
    _active = loaded.length - 1;
    _revision++;
    return true;
  }

  // The bottom layer of a bitmap without alpha takes every color as opaque.
  int _stored(int color) => isPng || _active > 0 ? color : color | 0xFF000000;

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
    final from = _pixels[y * width + x];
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
    for (final c in _composite) {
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
