import "dart:convert";
import "dart:typed_data";

import "../classic_sheets.dart";
import "../classic_sprites.dart";
import "starter_bitmap.dart";

const int _face = StarterColors.face;
const int _display = StarterColors.display;
const int _accent = StarterColors.accent;
const int _ink = StarterColors.ink;
const int _dim = StarterColors.dim;

/// The files a new classic skin starts from: every bitmap at its full size,
/// painted here from plain plates and the starter's own letters, and the two
/// text files that color the playlist and the visualizer.
///
/// `nums_ex.bmp` is left out, so the time display uses `numbers.bmp`.
Map<String, Uint8List> classicStarterFiles() => {
  "main.bmp": _main().toBmp(),
  "titlebar.bmp": _titlebar().toBmp(),
  "cbuttons.bmp": _transport().toBmp(),
  "shufrep.bmp": _toggles().toBmp(),
  "volume.bmp": _slider("volume", x: 0, width: 68).toBmp(),
  "balance.bmp": _slider("balance", x: 9, width: 38).toBmp(),
  "posbar.bmp": _seek().toBmp(),
  "monoster.bmp": _channels().toBmp(),
  "playpaus.bmp": _playState().toBmp(),
  "numbers.bmp": _numbers().toBmp(),
  "text.bmp": _text().toBmp(),
  "eqmain.bmp": _equalizer().toBmp(),
  "eq_ex.bmp": _equalizerShade().toBmp(),
  "pledit.bmp": _playlist().toBmp(),
  "gen.bmp": _general().toBmp(),
  "video.bmp": _video().toBmp(),
  "pledit.txt": _text8(
    "[Text]\n"
    "Normal=#4FD1C5\n"
    "Current=#E6EAF0\n"
    "NormalBG=#0F1216\n"
    "SelectedBG=#2E5C67\n"
    "Font=Arial\n",
  ),
  "viscolor.txt": _text8(_visColors()),
};

Uint8List _text8(String text) => Uint8List.fromList(utf8.encode(text));

StarterBitmap _sheet(String name) {
  final sheet = classicSheet(name)!;
  return StarterBitmap(sheet.width, sheet.height);
}

ClassicSprite _at(String id) => classicSprite(id)!;

/// A button on the sprite [id], labeled [label].
void _button(
  StarterBitmap bitmap,
  String id,
  String label, {
  int color = _ink,
}) {
  final s = _at(id);
  bitmap.button(
    s.x,
    s.y,
    s.w,
    s.h,
    pressed: id.endsWith(".pressed"),
    label: label,
    color: color,
  );
}

/// A title bar at ([x], [y]), [width] wide, lit while [active].
void _bar(
  StarterBitmap bitmap,
  int x,
  int y,
  int width,
  int height,
  String title, {
  required bool active,
}) {
  bitmap.plate(x, y, width, height);
  final color = active ? _accent : _dim;
  final wide = StarterBitmap.textWidth(title);
  final left = x + (width - wide) ~/ 2;
  // Two stripes on each side of the title, clear of the corner buttons.
  for (final row in [height ~/ 2 - 2, height ~/ 2 + 1]) {
    bitmap
      ..fill(x + 18, y + row, left - x - 24, 1, color)
      ..fill(
        left + wide + 6,
        y + row,
        x + width - 36 - left - wide - 6,
        1,
        color,
      );
  }
  bitmap.write(left, y + (height - 5) ~/ 2, title, color);
}

StarterBitmap _main() {
  final b = _sheet("main")..plate(0, 0, 275, 116, color: StarterColors.frame);
  for (final (x, y, w, h) in const [
    (9, 22, 93, 42), // the time and the visualizer
    (109, 24, 156, 12), // the song title
    (109, 40, 20, 10), // bit rate
    (154, 40, 15, 10), // sample rate
    (15, 71, 250, 12), // the seek bar
  ]) {
    b.plate(x, y, w, h, sunken: true, color: _display);
  }
  b
    ..write(132, 43, "KBPS", _dim)
    ..write(172, 43, "KHZ", _dim);
  return b;
}

StarterBitmap _titlebar() {
  final b = _sheet("titlebar");
  for (final (id, active) in const [
    ("titlebar.active", true),
    ("titlebar.inactive", false),
    ("titlebar.shade.active", true),
    ("titlebar.shade.inactive", false),
  ]) {
    final s = _at(id);
    _bar(
      b,
      s.x,
      s.y,
      s.w,
      s.h,
      id.contains("shade") ? "" : "AMPED",
      active: active,
    );
  }
  for (final (name, label) in const [
    ("menu", "="),
    ("minimize", "_"),
    ("close", "X"),
    ("shade", "^"),
    ("unshade", "-"),
  ]) {
    _button(b, "titlebar.$name", label);
    _button(b, "titlebar.$name.pressed", label, color: _accent);
  }
  // The clutter bar, then each of its letters lit.
  final bar = _at("titlebar.clutter");
  b.plate(bar.x, bar.y, bar.w, bar.h);
  var y = bar.y + 3;
  for (final (name, letter) in const [
    ("options", "O"),
    ("ontop", "A"),
    ("info", "I"),
    ("double", "D"),
    ("vis", "V"),
  ]) {
    b.write(bar.x + 2, y, letter, _dim);
    final lit = _at("titlebar.clutter.$name");
    b
      ..fill(lit.x, lit.y, lit.w, lit.h, _face)
      ..write(lit.x + 2, lit.y + 1, letter, _accent);
    y += 8;
  }
  // The small position bar of the shaded window, and its thumbs.
  b.plate(0, 36, 17, 7, sunken: true, color: _display);
  for (final x in const [17, 20, 23]) {
    b.fill(x, 36, 3, 7, _accent);
  }
  return b;
}

const List<String> _playMark = [
  "#....",
  "##...",
  "###..",
  "####.",
  "###..",
  "##...",
  "#....",
];

const Map<String, List<String>> _transportMarks = {
  "previous": [
    "#....#...#",
    "#...##..##",
    "#..###.###",
    "#.########",
    "#..###.###",
    "#...##..##",
    "#....#...#",
  ],
  "play": _playMark,
  "pause": [
    "##..##",
    "##..##",
    "##..##",
    "##..##",
    "##..##",
    "##..##",
    "##..##",
  ],
  "stop": [
    "#######",
    "#######",
    "#######",
    "#######",
    "#######",
    "#######",
    "#######",
  ],
  "next": [
    "#...#....#",
    "##..##...#",
    "###.###..#",
    "########.#",
    "###.###..#",
    "##..##...#",
    "#...#....#",
  ],
  "eject": [
    "....#....",
    "...###...",
    "..#####..",
    ".#######.",
    "#########",
    ".........",
    "#########",
  ],
};

StarterBitmap _transport() {
  final b = _sheet("cbuttons");
  for (final MapEntry(key: name, value: mark) in _transportMarks.entries) {
    for (final pressed in const [false, true]) {
      final id = "cbuttons.$name${pressed ? ".pressed" : ""}";
      _button(b, id, "");
      final s = _at(id);
      final shift = pressed ? 1 : 0;
      b.mark(
        s.x + (s.w - mark.first.length) ~/ 2 + shift,
        s.y + (s.h - mark.length) ~/ 2 + shift,
        mark,
        pressed ? _accent : _ink,
      );
    }
  }
  return b;
}

StarterBitmap _toggles() {
  final b = _sheet("shufrep");
  for (final (name, label) in const [
    ("repeat", "REP"),
    ("shuffle", "SHUFFLE"),
    ("eq", "EQ"),
    ("playlist", "PL"),
  ]) {
    for (final state in const ["off", "off.pressed", "on", "on.pressed"]) {
      _button(
        b,
        "shufrep.$name.$state",
        label,
        color: state.startsWith("on") ? _accent : _dim,
      );
    }
  }
  return b;
}

/// The 28 pictures of the volume or balance track, [width] wide from [x], and
/// the two thumbs. Volume fills from the left, balance from the middle.
StarterBitmap _slider(String name, {required int x, required int width}) {
  final b = _sheet(name);
  for (var frame = 0; frame < 28; frame++) {
    final y = frame * 15;
    b.plate(x, y + 3, width, 7, sunken: true, color: _display);
    final inside = width - 2;
    if (name == "volume") {
      b.fill(x + 1, y + 4, inside * frame ~/ 27, 5, _accent);
    } else {
      final half = (inside ~/ 2) * frame ~/ 27;
      b.fill(x + width ~/ 2 - half, y + 4, half * 2 + 1, 5, _accent);
    }
  }
  for (final id in ["$name.thumb", "$name.thumb.pressed"]) {
    _button(b, id, "-");
  }
  return b;
}

StarterBitmap _seek() {
  final b = _sheet("posbar");
  final track = _at("posbar.track");
  b
    ..plate(0, 0, track.w, track.h, sunken: true, color: _display)
    ..fill(2, 4, track.w - 4, 2, StarterColors.face);
  _button(b, "posbar.thumb", "-");
  _button(b, "posbar.thumb.pressed", "-", color: _accent);
  return b;
}

StarterBitmap _channels() {
  final b = _sheet("monoster");
  for (final (name, label) in const [("stereo", "STEREO"), ("mono", "MONO")]) {
    for (final (state, color) in [("on", _accent), ("off", _dim)]) {
      final s = _at("monoster.$name.$state");
      b
        ..fill(s.x, s.y, s.w, s.h, _display)
        ..center(s.x, s.y, s.w, s.h, label, color);
    }
  }
  return b;
}

StarterBitmap _playState() {
  final b = _sheet("playpaus");
  b.fill(0, 0, b.width, b.height, _display);
  b
    ..mark(2, 1, _playMark, _accent)
    ..fill(11, 1, 2, 7, _accent)
    ..fill(15, 1, 2, 7, _accent)
    ..fill(20, 2, 5, 5, _accent)
    ..fill(36, 2, 2, 2, _accent);
  return b;
}

/// Ten seven-segment digits, 9x13 each, and the minus sign, which the player
/// cuts from the middle bar at (20, 6).
StarterBitmap _numbers() {
  final b = _sheet("numbers");
  b.fill(0, 0, b.width, b.height, _display);
  // Segments: top, top right, bottom right, bottom, bottom left, top left,
  // middle.
  const segments = [
    (2, 1, 5, 1),
    (7, 2, 1, 4),
    (7, 7, 1, 4),
    (2, 11, 5, 1),
    (1, 7, 1, 4),
    (1, 2, 1, 4),
    (2, 6, 5, 1),
  ];
  const digits = [
    "012345", "12", "01643", "01623", "5612", //
    "05623", "056423", "012", "0123456", "012356",
  ];
  for (var digit = 0; digit < 10; digit++) {
    for (var segment = 0; segment < segments.length; segment++) {
      if (!digits[digit].contains("$segment")) continue;
      final (x, y, w, h) = segments[segment];
      b.fill(digit * 9 + x, y, w, h, _accent);
    }
  }
  // Digit 2 has a middle bar, so the minus sign is already there.
  return b;
}

/// The small font: 31 cells of 5x6 in each of three rows.
StarterBitmap _text() {
  final b = _sheet("text");
  b.fill(0, 0, b.width, b.height, _display);
  const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ"@';
  const digits = "0123456789 .:()-'!_+\\/[]^&%,=\$#";
  for (var i = 0; i < letters.length; i++) {
    b.glyph(i * 5, 0, letters[i], _accent);
  }
  for (var i = 0; i < digits.length; i++) {
    b.glyph(i * 5, 6, digits[i], _accent);
  }
  b
    ..glyph(15, 12, "?", _accent)
    ..glyph(20, 12, "*", _accent);
  return b;
}

StarterBitmap _equalizer() {
  final b = _sheet("eqmain")..plate(0, 0, 275, 116, color: StarterColors.frame);
  b.plate(84, 15, 117, 23, sunken: true, color: _display);
  for (var band = 0; band <= 10; band++) {
    final x = band == 0 ? 21 : 78 + (band - 1) * 18;
    b.plate(x, 38, 14, 63, sunken: true, color: _display);
  }
  b
    ..write(16, 105, "PRE", _dim)
    ..write(45, 38, "+12", _dim)
    ..write(45, 98, "-12", _dim);
  for (final (band, label) in const [
    "70", "180", "320", "600", "1K", "3K", "6K", "12K", "14K", "16K", //
  ].indexed) {
    b.center(76 + band * 18, 104, 18, 7, label, _dim);
  }
  _bar(b, 0, 134, 275, 14, "EQUALIZER", active: true);
  _bar(b, 0, 149, 275, 14, "EQUALIZER", active: false);
  _button(b, "eqmain.close", "X");
  _button(b, "eqmain.close.pressed", "X", color: _accent);
  b.button(254, 137, 9, 9, pressed: false, label: "^");
  for (final (name, label) in const [("on", "ON"), ("auto", "AUTO")]) {
    for (final state in const ["off", "off.pressed", "on", "on.pressed"]) {
      _button(
        b,
        "eqmain.$name.$state",
        label,
        color: state.startsWith("on") ? _accent : _dim,
      );
    }
  }
  _button(b, "eqmain.presets", "PRESETS");
  _button(b, "eqmain.presets.pressed", "PRESETS", color: _accent);
  _button(b, "eqmain.thumb", "-");
  _button(b, "eqmain.thumb.pressed", "-", color: _accent);
  // The 28 pictures of a band's track, 14 to a row.
  for (var frame = 0; frame < 28; frame++) {
    final x = 13 + (frame % 14) * 15;
    final y = frame < 14 ? 164 : 229;
    b
      ..plate(x, y, 14, 63, sunken: true, color: _display)
      ..fill(x + 6, y + 3, 2, 57, StarterColors.face);
    final filled = 57 * frame ~/ 27;
    b.fill(x + 6, y + 60 - filled, 2, filled, _accent);
  }
  // The graph, the colors of its curve beside it, and the preamp's line.
  final graph = _at("eqmain.graph");
  b.fill(graph.x, graph.y, graph.w, graph.h, _display);
  b.fill(graph.x, graph.y + 9, graph.w, 1, StarterColors.face);
  b
    ..fill(115, 294, 1, 19, _accent)
    ..fill(0, 314, 113, 1, _face);
  return b;
}

StarterBitmap _equalizerShade() {
  final b = _sheet("eq_ex");
  _bar(b, 0, 0, 275, 14, "", active: true);
  _bar(b, 0, 15, 275, 14, "", active: false);
  for (final x in const [61, 163]) {
    for (final y in const [3, 18]) {
      b.plate(
        x,
        y + 2,
        97 - (x == 163 ? 53 : 0),
        5,
        sunken: true,
        color: _display,
      );
    }
  }
  b.button(254, 3, 9, 9, pressed: false, label: "^");
  b.button(1, 38, 9, 9, pressed: true, label: "^", color: _accent);
  b.button(1, 47, 9, 9, pressed: true, label: "^", color: _accent);
  b.button(11, 38, 9, 9, pressed: false, label: "X");
  b.button(11, 47, 9, 9, pressed: true, label: "X", color: _accent);
  for (final x in const [1, 4, 7, 11, 14, 17]) {
    b.fill(x, 30, 3, 7, _accent);
  }
  return b;
}

StarterBitmap _playlist() {
  final b = _sheet("pledit");
  for (final (state, y, active) in const [
    ("active", 0, true),
    ("inactive", 21, false),
  ]) {
    for (final part in const ["left", "title", "tile", "right"]) {
      // The pieces join side by side, so only the top and bottom are edged.
      final s = _at("pledit.top.$part.$state");
      b
        ..fill(s.x, s.y, s.w, s.h, _face)
        ..fill(s.x, s.y, s.w, 1, StarterColors.light)
        ..fill(s.x, s.y + s.h - 1, s.w, 1, StarterColors.shadow);
    }
    b.center(26, y, 100, 20, "PLAYLIST", active ? _accent : _dim);
    b.center(153 + 12, y + 3, 9, 9, "X", _ink);
  }
  for (final id in const [
    "pledit.side.left",
    "pledit.side.right",
    "pledit.bottom.left",
    "pledit.bottom.right",
  ]) {
    final s = _at(id);
    b.fill(s.x, s.y, s.w, s.h, _face);
  }
  b
    ..fill(11, 42, 1, 29, StarterColors.shadow)
    ..fill(31, 42, 1, 29, StarterColors.light);
  final track = _at("pledit.scroll.track");
  b.fill(track.x, track.y, track.w, track.h, _display);
  _button(b, "pledit.scroll.thumb", "");
  _button(b, "pledit.scroll.thumb.pressed", "");
  // The shaded playlist: its left end, middle and two right ends.
  b
    ..plate(72, 42, 25, 14)
    ..plate(72, 57, 25, 14)
    ..plate(99, 42, 50, 14)
    ..plate(99, 57, 50, 14);
  // The bottom edge: the four menu buttons, the mini transport and the list
  // button.
  for (final (i, label) in const ["ADD", "REM", "SEL", "MSC"].indexed) {
    b.button(14 + i * 29, 80, 22, 18, pressed: false, label: label);
  }
  b.button(232, 80, 22, 18, pressed: false, label: "LST");
  b.plate(132, 82, 90, 10, sunken: true, color: _display);
  b.write(137, 96, "-< > = [] >-", _dim);
  // The menus the buttons open: a column each, plain and under the pointer,
  // with a strip beside it. Rows are listed bottom up.
  const menus = [
    (0, 48, ["FILE", "DIR", "URL"]),
    (54, 100, ["SEL", "CROP", "ALL", "MSC"]),
    (104, 150, ["ALL", "NONE", "INV"]),
    (154, 200, ["OPT", "INFO", "SORT"]),
    (204, 250, ["NEW", "SAVE", "LOAD"]),
  ];
  const rows = [149, 130, 111, 168];
  for (final (x, strip, labels) in menus) {
    b.fill(strip, 111, 3, 18 * labels.length, _accent);
    for (final (i, label) in labels.indexed) {
      b.button(x, rows[i], 22, 18, pressed: false, label: label);
      b.button(
        x + 23,
        rows[i],
        22,
        18,
        pressed: true,
        label: label,
        color: _accent,
      );
    }
  }
  return b;
}

/// The frame of the general-purpose window, and its title's letters.
StarterBitmap _general() {
  final b = _sheet("gen");
  for (final y in const [0, 21]) {
    for (var x = 0; x < 156; x += 26) {
      b.plate(x, y, 25, 20);
    }
  }
  b
    ..fill(127, 42, 11, 29, _face)
    ..fill(139, 42, 8, 29, _face)
    ..fill(0, 42, 125, 14, _face)
    ..fill(0, 57, 125, 14, _face)
    ..fill(127, 72, 25, 14, _face)
    ..fill(158, 42, 11, 24, _face)
    ..fill(170, 42, 8, 24, _face)
    ..button(144, 3, 9, 9, pressed: false, label: "X")
    ..button(148, 42, 9, 9, pressed: true, label: "X", color: _accent);
  // A to Z, lit and not: the player tells them apart by the column of the
  // first pixel's color between them.
  for (final (y, color) in [(88, _accent), (96, _dim)]) {
    b.fill(0, y, b.width, 7, StarterColors.gutter);
    for (var letter = 0; letter < 26; letter++) {
      final x = 1 + letter * 6;
      b
        ..fill(x, y, 5, 7, _face)
        ..glyph(x + 1, y + 1, String.fromCharCode(65 + letter), color);
    }
  }
  return b;
}

StarterBitmap _video() {
  final b = _sheet("video");
  for (final (y, active) in const [(0, true), (21, false)]) {
    for (final x in const [0, 26, 52, 78, 104, 130, 156]) {
      b.plate(x, y, 25, 20);
    }
    b.center(26, y, 100, 20, "VIDEO", active ? _accent : _dim);
    b.center(167, y + 3, 9, 9, "X", _ink);
  }
  b
    ..fill(127, 42, 11, 29, _face)
    ..fill(139, 42, 8, 29, _face)
    ..fill(0, 42, 125, 38, _face)
    ..fill(0, 81, 125, 38, _face)
    ..fill(127, 81, 25, 38, _face);
  for (final (i, label) in const ["[]", "1X", "2X", "TV", "="].indexed) {
    b.button(9 + i * 15, 51, 15, 18, pressed: false, label: label);
    b.button(
      158 + i * 15,
      42,
      15,
      18,
      pressed: true,
      label: label,
      color: _accent,
    );
  }
  b.button(148, 42, 9, 9, pressed: true, label: "X", color: _accent);
  return b;
}

/// Background, grid, the spectrum from top to bottom, the oscilloscope and
/// the peaks, one color to a line.
String _visColors() {
  final colors = <(int, int, int)>[
    (15, 18, 22),
    (43, 48, 59),
    for (var i = 0; i < 16; i++) (79 + (15 - i) * 10, 209, 197 - (15 - i) * 8),
    for (var i = 0; i < 5; i++) (230 - i * 20, 234 - i * 18, 240 - i * 16),
    (230, 234, 240),
  ];
  return "${colors.map((c) => "${c.$1},${c.$2},${c.$3},").join("\n")}\n";
}
