import "package:amped_skin_project/amped_skin_project.dart";

/// A sprite a window shows and where its top left goes.
typedef WindowPart = (ClassicSprite sprite, int x, int y);

/// A song of the example playlist the preview shows.
typedef ExampleSong = ({String title, String length});

/// What [window] shows with a song loaded and stopped at 0:00, back to front:
/// its elements, and the digits, lights and lettering the player draws over
/// them.
List<WindowPart> windowParts(
  ClassicWindow window, {
  required bool Function(String sheet) has,
  String title = "",
}) => [
  for (final element in window.elements) ?_part(element),
  if (window == ClassicWindow.main) ..._mainState(has: has, title: title),
  if (window == ClassicWindow.playlist)
    if (classicSprite("pledit.scroll.thumb") case final thumb?)
      (thumb, 260, 20),
];

/// The volume the preview is set to, as one of the 28 pictures of its track.
const int _volume = 22;

/// What a window draws of an element: its picture, or a slider's thumb.
WindowPart? _part(ClassicElement element) {
  if (element.kind != ClassicElementKind.slider) {
    // The equalizer and the playlist are open, so their buttons are lit.
    final image = switch (element.id) {
      "EqToggle" || "PlaylistToggle" => element.active ?? element.image,
      _ => element.image,
    };
    final sprite = classicSprite(image);
    if (sprite == null) return null;
    final shown = element.id == "Volume.track"
        ? ClassicSprite(
            sprite.id,
            sprite.sheet,
            sprite.x,
            _volume * 15,
            sprite.w,
            sprite.h,
          )
        : sprite;
    return (shown, element.x, element.y);
  }
  final thumb = classicSprite(element.thumb ?? "");
  if (thumb == null) return null;
  final room = (element.w ?? thumb.w) - thumb.w;
  final along = switch (element.id) {
    "Seeker" => 0,
    "Volume" => room * _volume ~/ 27,
    _ => room ~/ 2,
  };
  return (
    thumb,
    element.x + along,
    element.y + ((element.h ?? thumb.h) - thumb.h) ~/ 2,
  );
}

List<WindowPart> _mainState({
  required bool Function(String sheet) has,
  required String title,
}) {
  final numbers = has("nums_ex") ? "nums_ex" : "numbers";
  return [
    for (final (id, x, y) in [
      ("titlebar.clutter", 10, 22),
      ("playpaus.stop", 26, 28),
      // 00:00; the player leaves the first minute digit's zero in place.
      ("$numbers.digit.0", 48, 26),
      ("$numbers.digit.0", 60, 26),
      ("$numbers.digit.0", 78, 26),
      ("$numbers.digit.0", 90, 26),
      ("monoster.mono.off", 212, 41),
      ("monoster.stereo.on", 239, 41),
    ])
      if (classicSprite(id) case final sprite?) (sprite, x, y),
    ..._lettering(title, 111, 27, 30),
    ..._lettering("192", 111, 43, 3),
    ..._lettering("44", 156, 43, 2),
  ];
}

// The cells of the second row of `text.bmp`, in order.
const String _second = "0123456789 .:()-'!_+\\/[]^&%,=\$#";

/// [text] in the letters of `text.bmp`, cut off after [most] characters. A
/// character the sheet has no cell for is left blank.
Iterable<WindowPart> _lettering(String text, int x, int y, int most) sync* {
  final letters = text.toUpperCase();
  for (var i = 0; i < letters.length && i < most; i++) {
    final code = letters.codeUnitAt(i);
    final (column, row) = code >= 0x41 && code <= 0x5A
        ? (code - 0x41, 0)
        : (_second.indexOf(letters[i]), 6);
    if (column < 0 || letters[i] == " ") continue;
    yield (
      ClassicSprite("text.glyphs", "text", column * 5, row, 5, 6),
      x + i * 5,
      y,
    );
  }
}

/// The file name, without its suffix, of the cursor a classic skin shows at
/// [x], [y] of [window], as the player picks it.
String cursorAt(ClassicWindow window, int x, int y) {
  bool within(int left, int top, int width, int height) =>
      x >= left && x < left + width && y >= top && y < top + height;
  return switch (window) {
    ClassicWindow.main => switch (null) {
      _ when within(6, 3, 9, 9) => "mainmenu",
      _ when within(244, 3, 9, 9) => "min",
      _ when within(254, 3, 9, 9) => "winbut",
      _ when within(264, 3, 9, 9) => "close",
      _ when y < 14 => "titlebar",
      _ when within(111, 24, 154, 9) => "songname",
      _ when within(16, 72, 248, 10) => "posbar",
      _ when within(107, 57, 68, 13) || within(177, 57, 38, 13) => "volbal",
      _ => "normal",
    },
    ClassicWindow.eq => switch (null) {
      _ when within(264, 3, 9, 9) => "eqclose",
      _ when y < 14 => "eqtitle",
      _ when within(21, 38, 14, 63) || within(78, 38, 176, 63) => "eqslid",
      _ => "eqnormal",
    },
    ClassicWindow.playlist => switch (null) {
      _ when within(264, 3, 9, 9) => "pclose",
      _ when within(254, 3, 9, 9) => "pwinbut",
      _ when y < 20 => "ptbar",
      _ when within(255, 20, 20, 174) => "pvscroll",
      _ when within(255, 212, 20, 20) => "psize",
      _ => "pnormal",
    },
  };
}
