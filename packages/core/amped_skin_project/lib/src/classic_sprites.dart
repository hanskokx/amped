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
/// `genex`, `mb` and `avs` are bitmaps a skin may carry too (see
/// `SkinProject.classicBitmaps`). The player draws nothing from them, so they
/// have no table and a conversion carries those files over untouched.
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
  "eq_ex",
  "pledit",
  "gen",
  "video",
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
  // The band sliders' tracks: 28 pictures in two rows, one for each height
  // of the thumb. The lowest, the middle and the highest are tabled.
  const ClassicSprite("eqmain.slider.low", "eqmain", 13, 164, 14, 63),
  const ClassicSprite("eqmain.slider.middle", "eqmain", 13, 229, 14, 63),
  const ClassicSprite("eqmain.slider.high", "eqmain", 208, 229, 14, 63),

  // eq_ex: the windowshade equalizer, its buttons pressed, and the little
  // thumbs of its volume and speed sliders.
  const ClassicSprite("eq_ex.shade.active", "eq_ex", 0, 0, 275, 14),
  const ClassicSprite("eq_ex.shade.inactive", "eq_ex", 0, 15, 275, 14),
  const ClassicSprite("eq_ex.shade.pressed", "eq_ex", 1, 38, 9, 9),
  const ClassicSprite("eq_ex.close", "eq_ex", 11, 38, 9, 9),
  const ClassicSprite("eq_ex.close.pressed", "eq_ex", 11, 47, 9, 9),
  const ClassicSprite("eq_ex.unshade.pressed", "eq_ex", 1, 47, 9, 9),
  const ClassicSprite("eq_ex.volume.thumb.low", "eq_ex", 1, 30, 3, 7),
  const ClassicSprite("eq_ex.volume.thumb.middle", "eq_ex", 4, 30, 3, 7),
  const ClassicSprite("eq_ex.volume.thumb.high", "eq_ex", 7, 30, 3, 7),
  const ClassicSprite("eq_ex.speed.thumb.low", "eq_ex", 11, 30, 3, 7),
  const ClassicSprite("eq_ex.speed.thumb.middle", "eq_ex", 14, 30, 3, 7),
  const ClassicSprite("eq_ex.speed.thumb.high", "eq_ex", 17, 30, 3, 7),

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
  const ClassicSprite("pledit.side.right", "pledit", 31, 42, 20, 29),
  const ClassicSprite("pledit.bottom.left", "pledit", 0, 72, 125, 38),
  const ClassicSprite("pledit.bottom.right", "pledit", 126, 72, 150, 38),
  const ClassicSprite("pledit.scroll.track", "pledit", 36, 42, 8, 29),
  const ClassicSprite("pledit.scroll.thumb", "pledit", 52, 53, 8, 18),
  const ClassicSprite("pledit.scroll.thumb.pressed", "pledit", 61, 53, 8, 18),

  // gen: the frame of the other windows. The title bar's pieces in two
  // states, the sides, the bottom, the close button and the title's letters.
  const ClassicSprite("gen.top.left.active", "gen", 0, 0, 25, 20),
  const ClassicSprite("gen.top.left.inactive", "gen", 0, 21, 25, 20),
  const ClassicSprite("gen.top.title.left.active", "gen", 26, 0, 25, 20),
  const ClassicSprite("gen.top.title.left.inactive", "gen", 26, 21, 25, 20),
  const ClassicSprite("gen.top.title.tile.active", "gen", 52, 0, 25, 20),
  const ClassicSprite("gen.top.title.tile.inactive", "gen", 52, 21, 25, 20),
  const ClassicSprite("gen.top.title.right.active", "gen", 78, 0, 25, 20),
  const ClassicSprite("gen.top.title.right.inactive", "gen", 78, 21, 25, 20),
  const ClassicSprite("gen.top.tile.active", "gen", 104, 0, 25, 20),
  const ClassicSprite("gen.top.tile.inactive", "gen", 104, 21, 25, 20),
  const ClassicSprite("gen.top.right.active", "gen", 130, 0, 25, 20),
  const ClassicSprite("gen.top.right.inactive", "gen", 130, 21, 25, 20),
  const ClassicSprite("gen.side.left", "gen", 127, 42, 11, 29),
  const ClassicSprite("gen.side.right", "gen", 139, 42, 8, 29),
  const ClassicSprite("gen.side.left.lower", "gen", 158, 42, 11, 24),
  const ClassicSprite("gen.side.right.lower", "gen", 170, 42, 8, 24),
  const ClassicSprite("gen.bottom.left", "gen", 0, 42, 125, 14),
  const ClassicSprite("gen.bottom.tile", "gen", 127, 72, 25, 14),
  const ClassicSprite("gen.bottom.right", "gen", 0, 57, 125, 14),
  const ClassicSprite("gen.close", "gen", 144, 3, 9, 9),
  const ClassicSprite("gen.close.pressed", "gen", 148, 42, 9, 9),
  const ClassicSprite("gen.letters.active", "gen", 0, 88, 194, 7),
  const ClassicSprite("gen.letters.inactive", "gen", 0, 96, 194, 7),

  // video: the video window's frame and its five buttons.
  const ClassicSprite("video.top.left.active", "video", 0, 0, 25, 20),
  const ClassicSprite("video.top.left.inactive", "video", 0, 21, 25, 20),
  const ClassicSprite("video.top.title.active", "video", 26, 0, 100, 20),
  const ClassicSprite("video.top.title.inactive", "video", 26, 21, 100, 20),
  const ClassicSprite("video.top.tile.active", "video", 127, 0, 25, 20),
  const ClassicSprite("video.top.tile.inactive", "video", 127, 21, 25, 20),
  const ClassicSprite("video.top.right.active", "video", 153, 0, 25, 20),
  const ClassicSprite("video.top.right.inactive", "video", 153, 21, 25, 20),
  const ClassicSprite("video.side.left", "video", 127, 42, 11, 29),
  const ClassicSprite("video.side.right", "video", 139, 42, 8, 29),
  const ClassicSprite("video.bottom.left", "video", 0, 42, 125, 38),
  const ClassicSprite("video.bottom.tile", "video", 127, 81, 25, 38),
  const ClassicSprite("video.bottom.right", "video", 0, 81, 125, 38),
  const ClassicSprite("video.fullscreen", "video", 9, 51, 15, 18),
  const ClassicSprite("video.fullscreen.pressed", "video", 158, 42, 15, 18),
  const ClassicSprite("video.single", "video", 24, 51, 15, 18),
  const ClassicSprite("video.single.pressed", "video", 173, 42, 15, 18),
  const ClassicSprite("video.double", "video", 39, 51, 15, 18),
  const ClassicSprite("video.double.pressed", "video", 188, 42, 15, 18),
  const ClassicSprite("video.tv", "video", 54, 51, 15, 18),
  const ClassicSprite("video.tv.pressed", "video", 203, 42, 15, 18),
  const ClassicSprite("video.misc", "video", 69, 51, 15, 18),
  const ClassicSprite("video.misc.pressed", "video", 218, 42, 15, 18),
  const ClassicSprite("video.close", "video", 167, 3, 9, 9),
  const ClassicSprite("video.close.pressed", "video", 148, 42, 9, 9),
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
