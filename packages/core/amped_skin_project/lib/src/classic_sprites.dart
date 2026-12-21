/// Where the pictures are on the bitmaps of a classic skin.
///
/// These tables are plain data, written from how the classic window code
/// cuts its bitmaps. They sit in this pure Dart package, not next to the
/// widgets in `amped_classic_skin`, because the studio's converters (and the
/// web build) need them without Flutter.
library;

/// One picture on a classic bitmap: a rectangle with a name.
class ClassicSprite {
  const ClassicSprite(this.id, this.sheet, this.x, this.y, this.w, this.h);

  /// The sprite's name, `<sheet>.<part>`: unique in the whole table.
  final String id;

  /// The bitmap it is on, by name without the suffix (`cbuttons`).
  final String sheet;
  final int x;
  final int y;
  final int w;
  final int h;

  /// The id of the bitmap element a converted modern skin defines for it.
  String get bitmapId => "classic.$id";

  @override
  String toString() => "$id ($x,$y ${w}x$h)";
}

/// The suffixes a classic bitmap may have, in the order they are looked for.
const List<String> classicImageSuffixes = [".bmp", ".png", ".jpg", ".jpeg"];

/// The bitmaps that have sprites in [classicSprites].
///
/// `eq_ex`, `gen`, `genex`, `mb`, `avs` and `video` are bitmaps too (see
/// `SkinProject.classicBitmaps`); their sprites are not tabled yet, so a
/// conversion carries those files over untouched.
const List<String> classicSpriteSheets = [
  "main",
  "titlebar",
  "cbuttons",
  "shufrep",
  "volume",
  "balance",
  "posbar",
  "numbers",
  "nums_ex",
  "playpaus",
  "monoster",
  "text",
  "eqmain",
  "pledit",
];

/// The sprites of the classic bitmaps.
final List<ClassicSprite> classicSprites = List.unmodifiable([
  // main: the whole main window.
  const ClassicSprite("main.background", "main", 0, 0, 275, 116),

  // titlebar: the bar in two states, its buttons, and the menu strip.
  const ClassicSprite("titlebar.active", "titlebar", 27, 0, 275, 14),
  const ClassicSprite("titlebar.inactive", "titlebar", 27, 15, 275, 14),
  const ClassicSprite("titlebar.shade.active", "titlebar", 27, 29, 275, 14),
  const ClassicSprite("titlebar.shade.inactive", "titlebar", 27, 42, 275, 14),
  const ClassicSprite("titlebar.menu", "titlebar", 0, 0, 9, 9),
  const ClassicSprite("titlebar.menu.pressed", "titlebar", 0, 9, 9, 9),
  const ClassicSprite("titlebar.minimize", "titlebar", 9, 0, 9, 9),
  const ClassicSprite("titlebar.minimize.pressed", "titlebar", 9, 9, 9, 9),
  const ClassicSprite("titlebar.close", "titlebar", 18, 0, 9, 9),
  const ClassicSprite("titlebar.close.pressed", "titlebar", 18, 9, 9, 9),
  const ClassicSprite("titlebar.shade", "titlebar", 0, 18, 9, 9),
  const ClassicSprite("titlebar.shade.pressed", "titlebar", 9, 18, 9, 9),
  const ClassicSprite("titlebar.unshade", "titlebar", 0, 27, 9, 9),
  const ClassicSprite("titlebar.unshade.pressed", "titlebar", 9, 27, 9, 9),
  const ClassicSprite("titlebar.clutter", "titlebar", 304, 0, 8, 43),
  const ClassicSprite("titlebar.clutter.options", "titlebar", 304, 47, 8, 8),
  const ClassicSprite("titlebar.clutter.ontop", "titlebar", 312, 55, 8, 7),
  const ClassicSprite("titlebar.clutter.info", "titlebar", 320, 62, 8, 7),
  const ClassicSprite("titlebar.clutter.double", "titlebar", 328, 69, 8, 8),
  const ClassicSprite("titlebar.clutter.vis", "titlebar", 336, 77, 8, 7),

  // cbuttons: the five transport buttons and eject, normal over pressed.
  const ClassicSprite("cbuttons.previous", "cbuttons", 0, 0, 23, 18),
  const ClassicSprite("cbuttons.previous.pressed", "cbuttons", 0, 18, 23, 18),
  const ClassicSprite("cbuttons.play", "cbuttons", 23, 0, 23, 18),
  const ClassicSprite("cbuttons.play.pressed", "cbuttons", 23, 18, 23, 18),
  const ClassicSprite("cbuttons.pause", "cbuttons", 46, 0, 23, 18),
  const ClassicSprite("cbuttons.pause.pressed", "cbuttons", 46, 18, 23, 18),
  const ClassicSprite("cbuttons.stop", "cbuttons", 69, 0, 23, 18),
  const ClassicSprite("cbuttons.stop.pressed", "cbuttons", 69, 18, 23, 18),
  const ClassicSprite("cbuttons.next", "cbuttons", 92, 0, 22, 18),
  const ClassicSprite("cbuttons.next.pressed", "cbuttons", 92, 18, 22, 18),
  const ClassicSprite("cbuttons.eject", "cbuttons", 114, 0, 22, 16),
  const ClassicSprite("cbuttons.eject.pressed", "cbuttons", 114, 16, 22, 16),

  // shufrep: shuffle, repeat and the two window toggles, each off, off
  // pressed, on, on pressed.
  const ClassicSprite("shufrep.repeat.off", "shufrep", 0, 0, 28, 15),
  const ClassicSprite("shufrep.repeat.off.pressed", "shufrep", 0, 15, 28, 15),
  const ClassicSprite("shufrep.repeat.on", "shufrep", 0, 30, 28, 15),
  const ClassicSprite("shufrep.repeat.on.pressed", "shufrep", 0, 45, 28, 15),
  const ClassicSprite("shufrep.shuffle.off", "shufrep", 28, 0, 47, 15),
  const ClassicSprite("shufrep.shuffle.off.pressed", "shufrep", 28, 15, 47, 15),
  const ClassicSprite("shufrep.shuffle.on", "shufrep", 28, 30, 47, 15),
  const ClassicSprite("shufrep.shuffle.on.pressed", "shufrep", 28, 45, 47, 15),
  const ClassicSprite("shufrep.eq.off", "shufrep", 0, 61, 23, 12),
  const ClassicSprite("shufrep.eq.off.pressed", "shufrep", 46, 61, 23, 12),
  const ClassicSprite("shufrep.eq.on", "shufrep", 0, 73, 23, 12),
  const ClassicSprite("shufrep.eq.on.pressed", "shufrep", 46, 73, 23, 12),
  const ClassicSprite("shufrep.playlist.off", "shufrep", 23, 61, 23, 12),
  const ClassicSprite(
    "shufrep.playlist.off.pressed",
    "shufrep",
    69,
    61,
    23,
    12,
  ),
  const ClassicSprite("shufrep.playlist.on", "shufrep", 23, 73, 23, 12),
  const ClassicSprite("shufrep.playlist.on.pressed", "shufrep", 69, 73, 23, 12),

  // volume and balance: 28 track pictures (15 pixels apart, the first and
  // the last are tabled) and the thumb, normal and pressed.
  const ClassicSprite("volume.track.first", "volume", 0, 0, 68, 13),
  const ClassicSprite("volume.track.last", "volume", 0, 405, 68, 13),
  const ClassicSprite("volume.thumb", "volume", 15, 422, 14, 11),
  const ClassicSprite("volume.thumb.pressed", "volume", 0, 422, 14, 11),
  const ClassicSprite("balance.track.first", "balance", 9, 0, 38, 13),
  const ClassicSprite("balance.track.last", "balance", 9, 405, 38, 13),
  const ClassicSprite("balance.thumb", "balance", 15, 422, 14, 11),
  const ClassicSprite("balance.thumb.pressed", "balance", 0, 422, 14, 11),

  // posbar: the seek track and its thumb.
  const ClassicSprite("posbar.track", "posbar", 0, 0, 248, 10),
  const ClassicSprite("posbar.thumb", "posbar", 248, 0, 29, 10),
  const ClassicSprite("posbar.thumb.pressed", "posbar", 278, 0, 29, 10),

  // numbers and nums_ex: the ten digits, 9x13 each, and the minus sign.
  for (var d = 0; d < 10; d++)
    ClassicSprite("numbers.digit.$d", "numbers", d * 9, 0, 9, 13),
  const ClassicSprite("numbers.minus", "numbers", 20, 6, 5, 1),
  for (var d = 0; d < 10; d++)
    ClassicSprite("nums_ex.digit.$d", "nums_ex", d * 9, 0, 9, 13),
  const ClassicSprite("nums_ex.minus", "nums_ex", 99, 0, 9, 13),

  // playpaus: the play state icons and the "working" light.
  const ClassicSprite("playpaus.play", "playpaus", 0, 0, 9, 9),
  const ClassicSprite("playpaus.pause", "playpaus", 9, 0, 9, 9),
  const ClassicSprite("playpaus.stop", "playpaus", 18, 0, 9, 9),
  const ClassicSprite("playpaus.idle", "playpaus", 27, 0, 3, 9),
  const ClassicSprite("playpaus.working", "playpaus", 36, 0, 3, 9),

  // monoster: the two channel lights, lit over dim.
  const ClassicSprite("monoster.stereo.on", "monoster", 0, 0, 29, 12),
  const ClassicSprite("monoster.stereo.off", "monoster", 0, 12, 29, 12),
  const ClassicSprite("monoster.mono.on", "monoster", 29, 0, 27, 12),
  const ClassicSprite("monoster.mono.off", "monoster", 29, 12, 27, 12),

  // text: the small font, 5x6 cells in three rows of 31.
  const ClassicSprite("text.glyphs", "text", 0, 0, 155, 18),

  // eqmain: the equalizer window and its parts.
  const ClassicSprite("eqmain.background", "eqmain", 0, 0, 275, 116),
  const ClassicSprite("eqmain.titlebar.active", "eqmain", 0, 134, 275, 14),
  const ClassicSprite("eqmain.titlebar.inactive", "eqmain", 0, 149, 275, 14),
  const ClassicSprite("eqmain.close", "eqmain", 0, 116, 9, 9),
  const ClassicSprite("eqmain.close.pressed", "eqmain", 0, 125, 9, 9),
  const ClassicSprite("eqmain.shade", "eqmain", 254, 137, 9, 9),
  const ClassicSprite("eqmain.on.off", "eqmain", 10, 119, 25, 12),
  const ClassicSprite("eqmain.on.off.pressed", "eqmain", 128, 119, 25, 12),
  const ClassicSprite("eqmain.on.on", "eqmain", 69, 119, 25, 12),
  const ClassicSprite("eqmain.on.on.pressed", "eqmain", 187, 119, 25, 12),
  const ClassicSprite("eqmain.auto.off", "eqmain", 35, 119, 33, 12),
  const ClassicSprite("eqmain.auto.off.pressed", "eqmain", 153, 119, 33, 12),
  const ClassicSprite("eqmain.auto.on", "eqmain", 94, 119, 33, 12),
  const ClassicSprite("eqmain.auto.on.pressed", "eqmain", 212, 119, 33, 12),
  const ClassicSprite("eqmain.presets", "eqmain", 224, 164, 44, 12),
  const ClassicSprite("eqmain.presets.pressed", "eqmain", 224, 176, 44, 12),
  const ClassicSprite("eqmain.thumb", "eqmain", 0, 164, 11, 11),
  const ClassicSprite("eqmain.thumb.pressed", "eqmain", 0, 176, 11, 11),
  const ClassicSprite("eqmain.graph", "eqmain", 0, 294, 113, 19),

  // pledit: the playlist window's frame. The title bar is a left corner, a
  // title, a right corner and a tile between; each in two states.
  const ClassicSprite("pledit.top.left.active", "pledit", 0, 0, 25, 20),
  const ClassicSprite("pledit.top.left.inactive", "pledit", 0, 21, 25, 20),
  const ClassicSprite("pledit.top.title.active", "pledit", 26, 0, 100, 20),
  const ClassicSprite("pledit.top.title.inactive", "pledit", 26, 21, 100, 20),
  const ClassicSprite("pledit.top.tile.active", "pledit", 127, 0, 25, 20),
  const ClassicSprite("pledit.top.tile.inactive", "pledit", 127, 21, 25, 20),
  const ClassicSprite("pledit.top.right.active", "pledit", 153, 0, 25, 20),
  const ClassicSprite("pledit.top.right.inactive", "pledit", 153, 21, 25, 20),
  const ClassicSprite("pledit.side.left", "pledit", 0, 42, 12, 29),
  const ClassicSprite("pledit.side.right", "pledit", 31, 42, 25, 29),
  const ClassicSprite("pledit.bottom.left", "pledit", 0, 72, 125, 38),
  const ClassicSprite("pledit.bottom.right", "pledit", 126, 72, 150, 38),
  const ClassicSprite("pledit.scroll.track", "pledit", 36, 42, 8, 29),
  const ClassicSprite("pledit.scroll.thumb", "pledit", 52, 53, 8, 18),
  const ClassicSprite("pledit.scroll.thumb.pressed", "pledit", 61, 53, 8, 18),
]);

final Map<String, ClassicSprite> _byId = {
  for (final sprite in classicSprites) sprite.id: sprite,
};

final Map<String, ClassicSprite> _byBitmapId = {
  for (final sprite in classicSprites) sprite.bitmapId.toLowerCase(): sprite,
};

/// The sprite named [id] (`cbuttons.play`), or null.
ClassicSprite? classicSprite(String id) => _byId[id];

/// The sprite whose modern bitmap id is [bitmapId], or null.
ClassicSprite? classicSpriteForBitmap(String bitmapId) =>
    _byBitmapId[bitmapId.toLowerCase()];

/// The sprites on the bitmap [sheet] (`cbuttons`).
List<ClassicSprite> classicSpritesOf(String sheet) => [
  for (final sprite in classicSprites)
    if (sprite.sheet == sheet) sprite,
];
