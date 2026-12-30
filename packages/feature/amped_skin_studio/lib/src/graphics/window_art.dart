import "dart:math";
import "dart:typed_data";

import "package:amped_skin_project/amped_skin_project.dart";

import "bitmap_document.dart";
import "window_state.dart";

/// How art shows over any color, place by place: what is seen over a few
/// grays, and the way between them for every other color.
class ArtResponse {
  factory ArtResponse(BitmapDocument art) {
    final levels = art.mixesEvenly ? 2 : 9;
    return ArtResponse._([
      for (var i = 0; i < levels; i++)
        art.over(
          Uint32List(art.width * art.height)..fillRange(
            0,
            art.width * art.height,
            0xFF000000 | _gray(i, levels) * 0x010101,
          ),
        ),
    ]);
  }

  ArtResponse._(this._levels);

  final List<Uint32List> _levels;

  static int _gray(int level, int levels) =>
      (level * 255 / (levels - 1)).round();

  /// What is seen at [at] where [under] is beneath the art; opaque.
  int over(int at, int under) {
    var out = 0xFF000000;
    final count = _levels.length;
    for (final shift in const [16, 8, 0]) {
      final beneath = (under >> shift) & 0xFF;
      final low = min(beneath * (count - 1) ~/ 255, count - 2);
      final from = _gray(low, count), to = _gray(low + 1, count);
      final a = (_levels[low][at] >> shift) & 0xFF;
      final b = (_levels[low + 1][at] >> shift) & 0xFF;
      out |= (a + ((b - a) * (beneath - from) / (to - from)).round()) << shift;
    }
    return out;
  }

  /// How much of what is beneath [at] the art hides, from 0 to 1.
  double hidden(int at) {
    var through = 0;
    for (final shift in const [16, 8, 0]) {
      through +=
          ((_levels.last[at] >> shift) & 0xFF) -
          ((_levels.first[at] >> shift) & 0xFF);
    }
    return 1 - through / 765;
  }
}

// A lit state is made lighter and a pressed one darker as far as the art hides
// what told them apart.
int _shaded(int color, ClassicArtShade shade, double hidden) {
  var out = color & 0xFF000000;
  for (final shift in const [16, 8, 0]) {
    var c = ((color >> shift) & 0xFF).toDouble();
    if (shade.isLit) c += (255 - c) * 0.3 * hidden;
    if (shade.isPressed) c *= 1 - 0.25 * hidden;
    out |= c.round() << shift;
  }
  return out;
}

/// The layer of art for a bitmap of [width] by [height] pixels, [original]
/// being it without one: what [placements] change of it, and clear elsewhere.
/// Null where they change nothing.
Uint32List? sliceWindowArt(
  ArtResponse art,
  Iterable<ClassicArtPlacement> placements, {
  required Uint32List original,
  required int width,
  required int height,
}) {
  final out = Uint32List(width * height);
  var changed = false;
  for (final p in placements) {
    for (var dy = 0; dy < p.height && p.y + dy < height; dy++) {
      for (var dx = 0; dx < p.width && p.x + dx < width; dx++) {
        final at = (p.y + dy) * width + p.x + dx;
        final under = original[at];
        // A clear pixel of a `.png` stays clear: it is the sprite's shape.
        if (under >>> 24 == 0) continue;
        final on =
            (p.atY + dy % p.tileHeight) * classicArtWidth +
            p.atX +
            dx % p.tileWidth;
        final hidden = art.hidden(on);
        final color = _shaded(art.over(on, under), p.shade, hidden);
        if (color == (under | 0xFF000000)) continue;
        out[at] = color;
        changed = true;
      }
    }
  }
  return changed ? out : null;
}

/// What the windows show beneath the art ([backdrop]) and over it ([cover],
/// clear where the art is seen).
typedef WindowsAround = ({Uint32List backdrop, Uint32List cover});

/// The windows as the bitmaps of [sheet] draw them without art, the parts not
/// in [shown] drawn over it. The playlist's list is [listColor], which no art
/// reaches.
WindowsAround windowsAround(
  BitmapDocument? Function(String name) sheet, {
  required Set<String> shown,
  required int listColor,
  String title = "",
}) {
  const width = classicArtWidth, height = classicArtHeight;
  final backdrop = Uint32List(width * height)
    ..fillRange(0, width * height, 0xFF000000);
  final cover = Uint32List(width * height);
  final originals = <String, (BitmapDocument, Uint32List)?>{};
  (BitmapDocument, Uint32List)? original(String name) =>
      originals.putIfAbsent(name, () {
        final document = sheet(name);
        return document == null ? null : (document, document.beneathWindowArt);
      });

  void draw(ClassicSprite sprite, int left, int top, {required bool art}) {
    final from = original(sprite.sheet);
    if (from == null) return;
    final (document, pixels) = from;
    for (var dy = 0; dy < sprite.h; dy++) {
      final y = top + dy, sy = sprite.y + dy;
      if (y >= height || sy >= document.height) break;
      for (var dx = 0; dx < sprite.w; dx++) {
        final x = left + dx, sx = sprite.x + dx;
        if (x >= width || sx >= document.width) break;
        final color = pixels[sy * document.width + sx];
        if (color >>> 24 == 0) continue;
        backdrop[y * width + x] = color | 0xFF000000;
        cover[y * width + x] = art ? 0 : color | 0xFF000000;
      }
    }
  }

  bool has(String name) => original(name) != null;
  for (final window in ClassicWindow.values) {
    final top = classicArtTop(window);
    if (window == ClassicWindow.playlist) {
      for (var y = top + 20; y < top + 194; y++) {
        cover.fillRange(y * width + 12, y * width + 255, listColor);
      }
    }
    final parts = [
      ...windowParts(window, has: has, title: title),
      // Drawn with the background by the window view, parts of their own here.
      if (window == ClassicWindow.main)
        for (final (id, x) in [("titlebar.menu", 6), ("titlebar.shade", 254)])
          (classicSprite(id)!, x, 3),
    ];
    for (final (sprite, x, y) in parts) {
      final part = classicArtPartOf(sprite.id);
      draw(sprite, x, top + y, art: part == null || shown.contains(part.id));
    }
  }
  return (backdrop: backdrop, cover: cover);
}
