import "classic_layout.dart";
import "classic_sprites.dart";

/// The places the player draws something over the bitmap [sheet]
/// (`main`, `eqmain`, `pledit`), in that bitmap's pixels. Empty for every
/// other bitmap.
///
/// What a modern layout holds comes from [ClassicWindow.elements]; the rest
/// the player draws in code, and is written from the window code of
/// `amped_classic_skin`.
List<ClassicSprite> classicSpots(String sheet) => switch (sheet) {
  "main" => [..._elements(ClassicWindow.main), ..._main],
  "eqmain" => [..._elements(ClassicWindow.eq), ..._eq],
  "pledit" => _playlist,
  _ => const [],
};

Iterable<ClassicSprite> _elements(ClassicWindow window) sync* {
  final sheet = window == ClassicWindow.main ? "main" : "eqmain";
  for (final element in window.elements) {
    // The window itself, and a slider's track under the slider.
    if (element.id == "Background" || element.id.endsWith(".track")) continue;
    final image = classicSprite(element.image)!;
    yield ClassicSprite(
      "$sheet.${element.id}",
      sheet,
      element.x,
      element.y,
      element.w ?? image.w,
      element.h ?? image.h,
    );
  }
}

const List<ClassicSprite> _main = [
  ClassicSprite("main.Menu", "main", 6, 3, 9, 9),
  ClassicSprite("main.Shade", "main", 254, 3, 9, 9),
  ClassicSprite("main.clutterBar", "main", 10, 22, 8, 43),
  ClassicSprite("main.playState", "main", 24, 28, 11, 9),
  ClassicSprite("main.time", "main", 36, 26, 63, 13),
  ClassicSprite("main.title", "main", 111, 27, 154, 6),
  ClassicSprite("main.visualizer", "main", 24, 43, 76, 16),
  ClassicSprite("main.kbps", "main", 111, 43, 15, 6),
  ClassicSprite("main.khz", "main", 156, 43, 10, 6),
  ClassicSprite("main.mono", "main", 212, 41, 27, 12),
  ClassicSprite("main.stereo", "main", 239, 41, 29, 12),
];

const List<ClassicSprite> _eq = [
  ClassicSprite("eqmain.Shade", "eqmain", 254, 3, 9, 9),
];

// The playlist's window has no background bitmap: these are on the pieces of
// its frame. The title bar's right corner is there in both its states.
const List<ClassicSprite> _playlist = [
  ClassicSprite("pledit.Shade", "pledit", 157, 3, 9, 9),
  ClassicSprite("pledit.Close", "pledit", 167, 3, 9, 9),
  ClassicSprite("pledit.Shade", "pledit", 157, 24, 9, 9),
  ClassicSprite("pledit.Close", "pledit", 167, 24, 9, 9),
  ClassicSprite("pledit.add", "pledit", 14, 80, 22, 18),
  ClassicSprite("pledit.remove", "pledit", 43, 80, 22, 18),
  ClassicSprite("pledit.select", "pledit", 72, 80, 22, 18),
  ClassicSprite("pledit.misc", "pledit", 101, 80, 22, 18),
  ClassicSprite("pledit.runningTime", "pledit", 133, 82, 90, 6),
  ClassicSprite("pledit.time", "pledit", 189, 92, 34, 9),
  ClassicSprite("pledit.transport", "pledit", 132, 95, 54, 8),
  ClassicSprite("pledit.list", "pledit", 232, 80, 22, 18),
  ClassicSprite("pledit.resize", "pledit", 256, 90, 20, 20),
  ClassicSprite("pledit.scrollThumb", "pledit", 36, 42, 8, 18),
];
