/// The classic windows as a modern skin lays them out: which element sits
/// where, with which sprites. A converted skin is generated from this table,
/// and a modern skin is a pure classic re-skin exactly when it matches it.
library;

import "classic_sprites.dart";

/// What an element of a modern layout is.
enum ClassicElementKind {
  /// A fixed picture (`layer`).
  layer("layer"),

  /// A push button (`button`).
  button("button"),

  /// A two-state button (`togglebutton`).
  toggle("togglebutton"),

  /// A slider with a thumb (`slider`).
  slider("slider");

  const ClassicElementKind(this.tag);

  /// The XML tag.
  final String tag;
}

/// One element of a classic window as a modern layout holds it.
class ClassicElement {
  const ClassicElement({
    required this.id,
    required this.kind,
    required this.x,
    required this.y,
    required this.image,
    this.down,
    this.active,
    this.thumb,
    this.downThumb,
    this.w,
    this.h,
    this.action,
    this.param,
    this.vertical = false,
    this.cfgattrib,
  });

  final String id;
  final ClassicElementKind kind;
  final int x;
  final int y;

  /// The sprite ids it shows (see [ClassicSprite.id]).
  final String image;
  final String? down;
  final String? active;
  final String? thumb;
  final String? downThumb;

  /// A size, for the elements that are not as big as their picture.
  final int? w;
  final int? h;
  final String? action;

  /// Which one of its kind the [action] is about (a band of the equalizer).
  final String? param;

  /// Whether a slider goes up and down.
  final bool vertical;
  final String? cfgattrib;

  /// The sprite ids this element needs.
  List<String> get sprites => [
    image,
    ?down,
    ?active,
    ?thumb,
    ?downThumb,
  ];

  /// The element's attributes as the modern XML spells them, lower-cased
  /// names, without the `id`.
  Map<String, String> get attributes => {
    "x": "$x",
    "y": "$y",
    if (w != null) "w": "$w",
    if (h != null) "h": "$h",
    "image": "classic.$image",
    if (down != null) "downimage": "classic.$down",
    if (active != null) "activeimage": "classic.$active",
    if (thumb != null) "thumb": "classic.$thumb",
    if (downThumb != null) "downthumb": "classic.$downThumb",
    if (action != null) "action": action!,
    if (param != null) "param": param!,
    if (vertical) "orientation": "v",
    if (cfgattrib != null) "cfgattrib": cfgattrib!,
  };
}

/// The three windows a classic skin has.
enum ClassicWindow {
  /// The player.
  main("main", 275, 116),

  /// The equalizer.
  eq("eq", 275, 116),

  /// The playlist's frame.
  playlist("pl", 275, 232);

  const ClassicWindow(this.container, this.width, this.height);

  /// The id of the modern container (and of its one layout's file name).
  final String container;
  final int width;
  final int height;

  /// The layout every classic window has in a converted skin.
  static const String layoutId = "normal";

  /// The window whose container id is [id], or null.
  static ClassicWindow? forContainer(String id) {
    for (final window in values) {
      if (window.container == id.toLowerCase()) return window;
    }
    return null;
  }

  /// The elements of the window, back to front.
  List<ClassicElement> get elements => switch (this) {
    main => _main,
    eq => _eq,
    playlist => _playlist,
  };
}

const _button = ClassicElementKind.button;
const _layer = ClassicElementKind.layer;
const _toggle = ClassicElementKind.toggle;
const _slider = ClassicElementKind.slider;

const List<ClassicElement> _main = [
  ClassicElement(
    id: "Background",
    kind: _layer,
    x: 0,
    y: 0,
    image: "main.background",
  ),
  ClassicElement(
    id: "Titlebar",
    kind: _layer,
    x: 0,
    y: 0,
    image: "titlebar.active",
  ),
  ClassicElement(
    id: "Minimize",
    kind: _button,
    x: 244,
    y: 3,
    image: "titlebar.minimize",
    down: "titlebar.minimize.pressed",
    action: "MINIMIZE",
  ),
  ClassicElement(
    id: "Close",
    kind: _button,
    x: 264,
    y: 3,
    image: "titlebar.close",
    down: "titlebar.close.pressed",
    action: "CLOSE",
  ),
  ClassicElement(
    id: "Previous",
    kind: _button,
    x: 16,
    y: 88,
    image: "cbuttons.previous",
    down: "cbuttons.previous.pressed",
    action: "PREV",
  ),
  ClassicElement(
    id: "Play",
    kind: _button,
    x: 39,
    y: 88,
    image: "cbuttons.play",
    down: "cbuttons.play.pressed",
    action: "PLAY",
  ),
  ClassicElement(
    id: "Pause",
    kind: _button,
    x: 62,
    y: 88,
    image: "cbuttons.pause",
    down: "cbuttons.pause.pressed",
    action: "PAUSE",
  ),
  ClassicElement(
    id: "Stop",
    kind: _button,
    x: 85,
    y: 88,
    image: "cbuttons.stop",
    down: "cbuttons.stop.pressed",
    action: "STOP",
  ),
  ClassicElement(
    id: "Next",
    kind: _button,
    x: 108,
    y: 88,
    image: "cbuttons.next",
    down: "cbuttons.next.pressed",
    action: "NEXT",
  ),
  ClassicElement(
    id: "Eject",
    kind: _button,
    x: 136,
    y: 89,
    image: "cbuttons.eject",
    down: "cbuttons.eject.pressed",
    action: "EJECT",
  ),
  ClassicElement(
    id: "Shuffle",
    kind: _toggle,
    x: 164,
    y: 89,
    image: "shufrep.shuffle.off",
    down: "shufrep.shuffle.off.pressed",
    active: "shufrep.shuffle.on",
    cfgattrib: "{45F3F7C1-A6F3-4EE6-A15E-125E92FC3F8D};Shuffle",
  ),
  ClassicElement(
    id: "Repeat",
    kind: _toggle,
    x: 210,
    y: 89,
    image: "shufrep.repeat.off",
    down: "shufrep.repeat.off.pressed",
    active: "shufrep.repeat.on",
    cfgattrib: "{45F3F7C1-A6F3-4EE6-A15E-125E92FC3F8D};Repeat",
  ),
  ClassicElement(
    id: "EqToggle",
    kind: _toggle,
    x: 219,
    y: 58,
    image: "shufrep.eq.off",
    down: "shufrep.eq.off.pressed",
    active: "shufrep.eq.on",
    action: "EQ_TOGGLE",
  ),
  ClassicElement(
    id: "PlaylistToggle",
    kind: _toggle,
    x: 242,
    y: 58,
    image: "shufrep.playlist.off",
    down: "shufrep.playlist.off.pressed",
    active: "shufrep.playlist.on",
    action: "PL_TOGGLE",
  ),
  ClassicElement(
    id: "Volume.track",
    kind: _layer,
    x: 107,
    y: 57,
    image: "volume.track.first",
  ),
  ClassicElement(
    id: "Volume",
    kind: _slider,
    x: 107,
    y: 57,
    w: 68,
    h: 13,
    image: "volume.track.first",
    thumb: "volume.thumb",
    downThumb: "volume.thumb.pressed",
    action: "VOLUME",
  ),
  ClassicElement(
    id: "Balance.track",
    kind: _layer,
    x: 177,
    y: 57,
    image: "balance.track.first",
  ),
  ClassicElement(
    id: "Balance",
    kind: _slider,
    x: 177,
    y: 57,
    w: 38,
    h: 13,
    image: "balance.track.first",
    thumb: "balance.thumb",
    downThumb: "balance.thumb.pressed",
    action: "PAN",
  ),
  ClassicElement(
    id: "Seeker.track",
    kind: _layer,
    x: 16,
    y: 72,
    image: "posbar.track",
  ),
  ClassicElement(
    id: "Seeker",
    kind: _slider,
    x: 16,
    y: 72,
    w: 248,
    h: 10,
    image: "posbar.track",
    thumb: "posbar.thumb",
    downThumb: "posbar.thumb.pressed",
    action: "SEEK",
  ),
];

const List<ClassicElement> _eq = [
  ClassicElement(
    id: "Background",
    kind: _layer,
    x: 0,
    y: 0,
    image: "eqmain.background",
  ),
  ClassicElement(
    id: "Titlebar",
    kind: _layer,
    x: 0,
    y: 0,
    image: "eqmain.titlebar.active",
  ),
  ClassicElement(
    id: "Graph",
    kind: _layer,
    x: 86,
    y: 17,
    image: "eqmain.graph",
  ),
  ClassicElement(
    id: "On",
    kind: _toggle,
    x: 14,
    y: 18,
    image: "eqmain.on.off",
    down: "eqmain.on.off.pressed",
    active: "eqmain.on.on",
    action: "EQ_ON",
  ),
  ClassicElement(
    id: "Auto",
    kind: _toggle,
    x: 39,
    y: 18,
    image: "eqmain.auto.off",
    down: "eqmain.auto.off.pressed",
    active: "eqmain.auto.on",
    action: "EQ_AUTO",
  ),
  ClassicElement(
    id: "Presets",
    kind: _button,
    x: 217,
    y: 18,
    image: "eqmain.presets",
    down: "eqmain.presets.pressed",
    action: "EQ_PRESETS",
  ),
  ClassicElement(
    id: "Close",
    kind: _button,
    x: 264,
    y: 3,
    image: "eqmain.close",
    down: "eqmain.close.pressed",
    action: "CLOSE",
  ),
  ClassicElement(
    id: "Preamp.track",
    kind: _layer,
    x: 21,
    y: 38,
    image: "eqmain.slider.middle",
  ),
  ClassicElement(
    id: "Preamp",
    kind: _slider,
    x: 21,
    y: 38,
    w: 14,
    h: 63,
    image: "eqmain.slider.middle",
    thumb: "eqmain.thumb",
    downThumb: "eqmain.thumb.pressed",
    action: "EQ_PREAMP",
    vertical: true,
  ),
  ClassicElement(
    id: "Band.1.track",
    kind: _layer,
    x: 78,
    y: 38,
    image: "eqmain.slider.middle",
  ),
  ClassicElement(
    id: "Band.1",
    kind: _slider,
    x: 78,
    y: 38,
    w: 14,
    h: 63,
    image: "eqmain.slider.middle",
    thumb: "eqmain.thumb",
    downThumb: "eqmain.thumb.pressed",
    action: "EQ_BAND",
    param: "1",
    vertical: true,
  ),
  ClassicElement(
    id: "Band.2.track",
    kind: _layer,
    x: 96,
    y: 38,
    image: "eqmain.slider.middle",
  ),
  ClassicElement(
    id: "Band.2",
    kind: _slider,
    x: 96,
    y: 38,
    w: 14,
    h: 63,
    image: "eqmain.slider.middle",
    thumb: "eqmain.thumb",
    downThumb: "eqmain.thumb.pressed",
    action: "EQ_BAND",
    param: "2",
    vertical: true,
  ),
  ClassicElement(
    id: "Band.3.track",
    kind: _layer,
    x: 114,
    y: 38,
    image: "eqmain.slider.middle",
  ),
  ClassicElement(
    id: "Band.3",
    kind: _slider,
    x: 114,
    y: 38,
    w: 14,
    h: 63,
    image: "eqmain.slider.middle",
    thumb: "eqmain.thumb",
    downThumb: "eqmain.thumb.pressed",
    action: "EQ_BAND",
    param: "3",
    vertical: true,
  ),
  ClassicElement(
    id: "Band.4.track",
    kind: _layer,
    x: 132,
    y: 38,
    image: "eqmain.slider.middle",
  ),
  ClassicElement(
    id: "Band.4",
    kind: _slider,
    x: 132,
    y: 38,
    w: 14,
    h: 63,
    image: "eqmain.slider.middle",
    thumb: "eqmain.thumb",
    downThumb: "eqmain.thumb.pressed",
    action: "EQ_BAND",
    param: "4",
    vertical: true,
  ),
  ClassicElement(
    id: "Band.5.track",
    kind: _layer,
    x: 150,
    y: 38,
    image: "eqmain.slider.middle",
  ),
  ClassicElement(
    id: "Band.5",
    kind: _slider,
    x: 150,
    y: 38,
    w: 14,
    h: 63,
    image: "eqmain.slider.middle",
    thumb: "eqmain.thumb",
    downThumb: "eqmain.thumb.pressed",
    action: "EQ_BAND",
    param: "5",
    vertical: true,
  ),
  ClassicElement(
    id: "Band.6.track",
    kind: _layer,
    x: 168,
    y: 38,
    image: "eqmain.slider.middle",
  ),
  ClassicElement(
    id: "Band.6",
    kind: _slider,
    x: 168,
    y: 38,
    w: 14,
    h: 63,
    image: "eqmain.slider.middle",
    thumb: "eqmain.thumb",
    downThumb: "eqmain.thumb.pressed",
    action: "EQ_BAND",
    param: "6",
    vertical: true,
  ),
  ClassicElement(
    id: "Band.7.track",
    kind: _layer,
    x: 186,
    y: 38,
    image: "eqmain.slider.middle",
  ),
  ClassicElement(
    id: "Band.7",
    kind: _slider,
    x: 186,
    y: 38,
    w: 14,
    h: 63,
    image: "eqmain.slider.middle",
    thumb: "eqmain.thumb",
    downThumb: "eqmain.thumb.pressed",
    action: "EQ_BAND",
    param: "7",
    vertical: true,
  ),
  ClassicElement(
    id: "Band.8.track",
    kind: _layer,
    x: 204,
    y: 38,
    image: "eqmain.slider.middle",
  ),
  ClassicElement(
    id: "Band.8",
    kind: _slider,
    x: 204,
    y: 38,
    w: 14,
    h: 63,
    image: "eqmain.slider.middle",
    thumb: "eqmain.thumb",
    downThumb: "eqmain.thumb.pressed",
    action: "EQ_BAND",
    param: "8",
    vertical: true,
  ),
  ClassicElement(
    id: "Band.9.track",
    kind: _layer,
    x: 222,
    y: 38,
    image: "eqmain.slider.middle",
  ),
  ClassicElement(
    id: "Band.9",
    kind: _slider,
    x: 222,
    y: 38,
    w: 14,
    h: 63,
    image: "eqmain.slider.middle",
    thumb: "eqmain.thumb",
    downThumb: "eqmain.thumb.pressed",
    action: "EQ_BAND",
    param: "9",
    vertical: true,
  ),
  ClassicElement(
    id: "Band.10.track",
    kind: _layer,
    x: 240,
    y: 38,
    image: "eqmain.slider.middle",
  ),
  ClassicElement(
    id: "Band.10",
    kind: _slider,
    x: 240,
    y: 38,
    w: 14,
    h: 63,
    image: "eqmain.slider.middle",
    thumb: "eqmain.thumb",
    downThumb: "eqmain.thumb.pressed",
    action: "EQ_BAND",
    param: "10",
    vertical: true,
  ),
];

/// The playlist's frame is laid out as fixed pieces: a title row of a left
/// corner, tiles, the title and a right corner; a column of six side tiles
/// each side; and the two bottom halves. Nothing resizes.
const List<ClassicElement> _playlist = [
  ClassicElement(
    id: "Top.left",
    kind: _layer,
    x: 0,
    y: 0,
    image: "pledit.top.left.active",
  ),
  ClassicElement(
    id: "Top.tile.1",
    kind: _layer,
    x: 25,
    y: 0,
    image: "pledit.top.tile.active",
  ),
  ClassicElement(
    id: "Top.tile.2",
    kind: _layer,
    x: 50,
    y: 0,
    image: "pledit.top.tile.active",
  ),
  ClassicElement(
    id: "Top.title",
    kind: _layer,
    x: 75,
    y: 0,
    image: "pledit.top.title.active",
  ),
  ClassicElement(
    id: "Top.tile.3",
    kind: _layer,
    x: 175,
    y: 0,
    image: "pledit.top.tile.active",
  ),
  ClassicElement(
    id: "Top.tile.4",
    kind: _layer,
    x: 200,
    y: 0,
    image: "pledit.top.tile.active",
  ),
  ClassicElement(
    id: "Top.tile.5",
    kind: _layer,
    x: 225,
    y: 0,
    image: "pledit.top.tile.active",
  ),
  ClassicElement(
    id: "Top.right",
    kind: _layer,
    x: 250,
    y: 0,
    image: "pledit.top.right.active",
  ),
  ClassicElement(
    id: "Side.left.1",
    kind: _layer,
    x: 0,
    y: 20,
    image: "pledit.side.left",
  ),
  ClassicElement(
    id: "Side.left.2",
    kind: _layer,
    x: 0,
    y: 49,
    image: "pledit.side.left",
  ),
  ClassicElement(
    id: "Side.left.3",
    kind: _layer,
    x: 0,
    y: 78,
    image: "pledit.side.left",
  ),
  ClassicElement(
    id: "Side.left.4",
    kind: _layer,
    x: 0,
    y: 107,
    image: "pledit.side.left",
  ),
  ClassicElement(
    id: "Side.left.5",
    kind: _layer,
    x: 0,
    y: 136,
    image: "pledit.side.left",
  ),
  ClassicElement(
    id: "Side.left.6",
    kind: _layer,
    x: 0,
    y: 165,
    image: "pledit.side.left",
  ),
  ClassicElement(
    id: "Side.right.1",
    kind: _layer,
    x: 255,
    y: 20,
    image: "pledit.side.right",
  ),
  ClassicElement(
    id: "Side.right.2",
    kind: _layer,
    x: 255,
    y: 49,
    image: "pledit.side.right",
  ),
  ClassicElement(
    id: "Side.right.3",
    kind: _layer,
    x: 255,
    y: 78,
    image: "pledit.side.right",
  ),
  ClassicElement(
    id: "Side.right.4",
    kind: _layer,
    x: 255,
    y: 107,
    image: "pledit.side.right",
  ),
  ClassicElement(
    id: "Side.right.5",
    kind: _layer,
    x: 255,
    y: 136,
    image: "pledit.side.right",
  ),
  ClassicElement(
    id: "Side.right.6",
    kind: _layer,
    x: 255,
    y: 165,
    image: "pledit.side.right",
  ),
  ClassicElement(
    id: "Bottom.left",
    kind: _layer,
    x: 0,
    y: 194,
    image: "pledit.bottom.left",
  ),
  ClassicElement(
    id: "Bottom.right",
    kind: _layer,
    x: 125,
    y: 194,
    image: "pledit.bottom.right",
  ),
];
