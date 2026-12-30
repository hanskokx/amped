/// The three classic windows stacked as one picture, and where each piece of a
/// classic bitmap sits on it, for art drawn across them to be cut back into
/// the bitmaps.
library;

import "classic_layout.dart";
import "classic_sprites.dart";

/// The size of the picture: the windows one above the other.
const int classicArtWidth = 275;
const int classicArtHeight = 464;

/// How far down the picture [window] starts.
int classicArtTop(ClassicWindow window) => switch (window) {
  ClassicWindow.main => 0,
  ClassicWindow.eq => 116,
  ClassicWindow.playlist => 232,
};

/// How a state is told from the plain one where art hides the difference.
enum ClassicArtShade {
  none(isLit: false, isPressed: false),
  lit(isLit: true, isPressed: false),
  pressed(isLit: false, isPressed: true),
  litPressed(isLit: true, isPressed: true);

  const ClassicArtShade({required this.isLit, required this.isPressed});

  final bool isLit;
  final bool isPressed;
}

/// A rectangle of a bitmap and the place of the picture it takes its art
/// from. A rectangle larger than the tile takes the same place over and over,
/// as a strip of frames or of letters does.
class ClassicArtPlacement {
  const ClassicArtPlacement(
    this.sheet,
    this.x,
    this.y,
    this.width,
    this.height, {
    required this.atX,
    required this.atY,
    int? tileWidth,
    int? tileHeight,
    this.shade = ClassicArtShade.none,
  }) : tileWidth = tileWidth ?? width,
       tileHeight = tileHeight ?? height;

  final String sheet;
  final int x;
  final int y;
  final int width;
  final int height;
  final int atX;
  final int atY;
  final int tileWidth;
  final int tileHeight;
  final ClassicArtShade shade;
}

/// A piece of a window that takes art or keeps its own pictures.
class ClassicArtPart {
  const ClassicArtPart(
    this.id,
    this.window,
    this.placements, {
    required this.sprites,
    this.shared = false,
    this.fixed = false,
  });

  /// The id of its plain sprite.
  final String id;
  final ClassicWindow window;
  final List<ClassicArtPlacement> placements;

  /// The ids of the sprites a window draws it with.
  final Set<String> sprites;

  /// Whether one picture is drawn in several places, so it cannot show the
  /// art of each. Such a part starts switched off.
  final bool shared;

  /// A window's background, which always takes the art.
  final bool fixed;
}

/// The name a window is switched off by, among the parts switched.
String classicArtWindowId(ClassicWindow window) => "window.${window.name}";

/// The windows that take art, where [toggled] is what was switched from how it
/// starts: every window starts on.
Set<ClassicWindow> classicArtWindows(Set<String> toggled) => {
  for (final window in ClassicWindow.values)
    if (!toggled.contains(classicArtWindowId(window))) window,
};

/// The ids of the parts that take art, where [toggled] are the parts and
/// windows switched from how they start. A window switched off takes none.
Set<String> classicArtShown(Set<String> toggled) {
  final windows = classicArtWindows(toggled);
  return {
    for (final part in classicArtParts)
      if (windows.contains(part.window) &&
          (part.fixed || part.shared == toggled.contains(part.id)))
        part.id,
  };
}

/// The part the sprite [id] belongs to, or null.
ClassicArtPart? classicArtPartOf(String id) => _bySprite[id];

final Map<String, ClassicArtPart> _bySprite = {
  for (final part in classicArtParts)
    for (final sprite in part.sprites) sprite: part,
};

const _lit = ClassicArtShade.lit;
const _pressed = ClassicArtShade.pressed;
const _litPressed = ClassicArtShade.litPressed;
const _plain = ClassicArtShade.none;

// The sprite [id] at [x], [y] of [window].
ClassicArtPlacement _at(
  ClassicWindow window,
  String id,
  int x,
  int y, [
  ClassicArtShade shade = _plain,
]) {
  final sprite = classicSprite(id)!;
  return ClassicArtPlacement(
    sprite.sheet,
    sprite.x,
    sprite.y,
    sprite.w,
    sprite.h,
    atX: x,
    atY: classicArtTop(window) + y,
    shade: shade,
  );
}

// A part whose sprites all sit at one place, named for the first of them.
ClassicArtPart _part(
  ClassicWindow window,
  int x,
  int y,
  Map<String, ClassicArtShade> states, {
  bool shared = false,
  bool fixed = false,
}) => ClassicArtPart(
  states.keys.first,
  window,
  [
    for (final MapEntry(key: id, value: shade) in states.entries)
      _at(window, id, x, y, shade),
  ],
  sprites: states.keys.toSet(),
  shared: shared,
  fixed: fixed,
);

ClassicArtPart _button(ClassicWindow window, int x, int y, String id) =>
    _part(window, x, y, {id: _plain, "$id.pressed": _pressed});

// A two-state button: `<id>.off` and `.on`, each also pressed.
ClassicArtPart _toggle(ClassicWindow window, int x, int y, String id) =>
    _part(window, x, y, {
      "$id.off": _plain,
      "$id.off.pressed": _pressed,
      "$id.on": _lit,
      "$id.on.pressed": _litPressed,
    });

// The 28 pictures of a main window slider's track, 15 pixels apart.
ClassicArtPart _track(String sheet, {required int x, required int at}) {
  final first = classicSprite("$sheet.track.first")!;
  return ClassicArtPart(
    "$sheet.track.first",
    ClassicWindow.main,
    [
      ClassicArtPlacement(
        sheet,
        x,
        0,
        first.w,
        // The last picture ends at its own height, not at the next one's top.
        27 * 15 + first.h,
        atX: at,
        atY: 57,
        tileWidth: first.w,
        tileHeight: 15,
      ),
    ],
    sprites: {"$sheet.track.first", "$sheet.track.last"},
  );
}

/// The parts of the picture, window by window.
final List<ClassicArtPart> classicArtParts = List.unmodifiable(_parts());

List<ClassicArtPart> _parts() {
  const main = ClassicWindow.main;
  const eq = ClassicWindow.eq;
  const list = ClassicWindow.playlist;
  return [
    _part(main, 0, 0, {"main.background": _plain}, fixed: true),
    _part(main, 0, 0, {
      "titlebar.active": _plain,
      "titlebar.inactive": _plain,
    }),
    _button(main, 6, 3, "titlebar.menu"),
    _button(main, 244, 3, "titlebar.minimize"),
    _button(main, 254, 3, "titlebar.shade"),
    _button(main, 264, 3, "titlebar.close"),
    ClassicArtPart(
      "titlebar.clutter",
      main,
      [
        _at(main, "titlebar.clutter", 10, 22),
        // The letters lit while they are held or switched on.
        for (final (id, y) in [
          ("titlebar.clutter.options", 3),
          ("titlebar.clutter.ontop", 11),
          ("titlebar.clutter.info", 18),
          ("titlebar.clutter.double", 25),
          ("titlebar.clutter.vis", 33),
        ])
          _at(main, id, 10, 22 + y, _lit),
      ],
      sprites: const {"titlebar.clutter"},
    ),
    ClassicArtPart(
      "playpaus.stop",
      main,
      [
        // Play, pause and stop take turns in one place, the lights beside.
        for (final id in ["playpaus.play", "playpaus.pause", "playpaus.stop"])
          _at(main, id, 26, 28),
        _at(main, "playpaus.idle", 24, 28),
        _at(main, "playpaus.working", 24, 28),
      ],
      sprites: const {
        "playpaus.stop",
        "playpaus.play",
        "playpaus.pause",
        "playpaus.idle",
        "playpaus.working",
      },
    ),
    ClassicArtPart(
      "numbers.digit.0",
      main,
      [
        for (final sheet in ["numbers", "nums_ex"])
          ClassicArtPlacement(
            sheet,
            0,
            0,
            // `nums_ex` has the minus sign after its ten digits.
            sheet == "numbers" ? 90 : 108,
            13,
            atX: 48,
            atY: 26,
            tileWidth: 9,
          ),
      ],
      sprites: const {"numbers.digit.0", "nums_ex.digit.0"},
      shared: true,
    ),
    const ClassicArtPart(
      "text.glyphs",
      main,
      [
        ClassicArtPlacement(
          "text",
          0,
          0,
          155,
          18,
          atX: 111,
          atY: 27,
          tileWidth: 5,
          tileHeight: 6,
        ),
      ],
      sprites: {"text.glyphs"},
      shared: true,
    ),
    _part(main, 212, 41, {
      "monoster.mono.off": _plain,
      "monoster.mono.on": _lit,
    }),
    _part(main, 239, 41, {
      "monoster.stereo.off": _plain,
      "monoster.stereo.on": _lit,
    }),
    _track("volume", x: 0, at: 107),
    _part(
      main,
      107 + 22 * (68 - 14) ~/ 27,
      58,
      {"volume.thumb": _plain, "volume.thumb.pressed": _pressed},
      shared: true,
    ),
    _track("balance", x: 9, at: 177),
    _part(
      main,
      177 + (38 - 14) ~/ 2,
      58,
      {"balance.thumb": _plain, "balance.thumb.pressed": _pressed},
      shared: true,
    ),
    _toggle(main, 219, 58, "shufrep.eq"),
    _toggle(main, 242, 58, "shufrep.playlist"),
    _part(main, 16, 72, {"posbar.track": _plain}),
    _part(
      main,
      16,
      72,
      {"posbar.thumb": _plain, "posbar.thumb.pressed": _pressed},
      shared: true,
    ),
    _button(main, 16, 88, "cbuttons.previous"),
    _button(main, 39, 88, "cbuttons.play"),
    _button(main, 62, 88, "cbuttons.pause"),
    _button(main, 85, 88, "cbuttons.stop"),
    _button(main, 108, 88, "cbuttons.next"),
    _button(main, 136, 89, "cbuttons.eject"),
    _toggle(main, 164, 89, "shufrep.shuffle"),
    _toggle(main, 210, 89, "shufrep.repeat"),

    _part(eq, 0, 0, {"eqmain.background": _plain}, fixed: true),
    _part(eq, 0, 0, {
      "eqmain.titlebar.active": _plain,
      "eqmain.titlebar.inactive": _plain,
    }),
    _button(eq, 264, 3, "eqmain.close"),
    _toggle(eq, 14, 18, "eqmain.on"),
    _toggle(eq, 39, 18, "eqmain.auto"),
    _button(eq, 217, 18, "eqmain.presets"),
    _part(eq, 86, 17, {"eqmain.graph": _plain}),
    ClassicArtPart(
      "eqmain.slider.middle",
      eq,
      [
        // Two rows of 14 pictures, one for each height of a thumb.
        for (final row in [164, 229])
          ClassicArtPlacement(
            "eqmain",
            13,
            row,
            14 * 15 - 1,
            63,
            atX: 21,
            atY: classicArtTop(eq) + 38,
            tileWidth: 15,
          ),
      ],
      sprites: const {
        "eqmain.slider.low",
        "eqmain.slider.middle",
        "eqmain.slider.high",
      },
      shared: true,
    ),
    _part(
      eq,
      22,
      64,
      {"eqmain.thumb": _plain, "eqmain.thumb.pressed": _pressed},
      shared: true,
    ),

    _part(list, 0, 0, {
      "pledit.top.left.active": _plain,
      "pledit.top.left.inactive": _plain,
    }),
    _part(
      list,
      25,
      0,
      {
        "pledit.top.tile.active": _plain,
        "pledit.top.tile.inactive": _plain,
      },
      shared: true,
    ),
    _part(list, 75, 0, {
      "pledit.top.title.active": _plain,
      "pledit.top.title.inactive": _plain,
    }),
    _part(list, 250, 0, {
      "pledit.top.right.active": _plain,
      "pledit.top.right.inactive": _plain,
    }),
    _part(list, 0, 20, {"pledit.side.left": _plain}, shared: true),
    _part(list, 255, 20, {"pledit.side.right": _plain}, shared: true),
    _part(list, 0, 194, {"pledit.bottom.left": _plain}, fixed: true),
    _part(list, 125, 194, {"pledit.bottom.right": _plain}, fixed: true),
    _part(
      list,
      260,
      20,
      {"pledit.scroll.thumb": _plain, "pledit.scroll.thumb.pressed": _pressed},
      shared: true,
    ),
  ];
}
