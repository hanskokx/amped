import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/src/graphics/sprite_label.dart";
import "package:amped_skin_studio/src/graphics/window_state.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  // The map's places are written from the window code; this holds them against
  // what the preview draws from the same.
  test("everything the preview draws has a place on the map", () {
    for (final (window, sheet) in [
      (ClassicWindow.main, "main"),
      (ClassicWindow.eq, "eqmain"),
    ]) {
      final places = [
        for (final s in classicSpots(sheet)) (s.x, s.y, s.x + s.w, s.y + s.h),
      ];
      for (final (sprite, x, y) in windowParts(
        window,
        has: (_) => true,
        title: "A",
      )) {
        // The window's own picture is what the map is on.
        if (sprite.id.endsWith(".background")) continue;
        expect(
          places.any((p) => x >= p.$1 && y >= p.$2 && x < p.$3 && y < p.$4),
          isTrue,
          reason: "$sheet ${sprite.id} at $x,$y",
        );
      }
    }
  });

  test("a part is named without its bitmap", () {
    expect(partName("main.time"), "Time");
    expect(partName("main.playState"), "Play state");
    expect(partName("titlebar.menu.pressed"), "Menu · pressed");
  });
}
