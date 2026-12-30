import "package:amped_skin_project/amped_skin_project.dart";
import "package:test/test.dart";

void main() {
  ClassicArtPart part(String id) =>
      classicArtParts.singleWhere((part) => part.id == id);

  test("the three windows are stacked into one canvas", () {
    expect(classicArtWidth, 275);
    expect(classicArtHeight, 464);
    expect(classicArtTop(ClassicWindow.eq), 116);
    expect(classicArtTop(ClassicWindow.playlist), 232);
  });

  test("a button's two pictures go to one place, the second pressed", () {
    final play = part("cbuttons.play");
    expect(
      [for (final p in play.placements) (p.x, p.y, p.atX, p.atY, p.shade)],
      [
        (23, 0, 39, 88, ClassicArtShade.none),
        (23, 18, 39, 88, ClassicArtShade.pressed),
      ],
    );
  });

  test("shared pieces and no others start switched off", () {
    final shared = {
      for (final p in classicArtParts)
        if (p.shared) p.id,
    };
    expect(shared, {
      "numbers.digit.0",
      "text.glyphs",
      "eqmain.slider.middle",
      "eqmain.thumb",
      "posbar.thumb",
      "volume.thumb",
      "balance.thumb",
      "pledit.top.tile.active",
      "pledit.side.left",
      "pledit.side.right",
      "pledit.scroll.thumb",
    });
    expect(classicArtShown(const {}), isNot(contains("eqmain.thumb")));
    expect(classicArtShown({"eqmain.thumb"}), contains("eqmain.thumb"));
  });

  test("a window's background cannot be switched off", () {
    expect(part("main.background").fixed, isTrue);
    expect(
      classicArtShown({"main.background"}),
      contains("main.background"),
    );
    expect(
      classicArtShown({"cbuttons.play"}),
      isNot(contains("cbuttons.play")),
    );
  });

  test("a window switched off takes nothing, its background too", () {
    final off = classicArtWindowId(ClassicWindow.eq);
    final shown = classicArtShown({off});
    expect(shown, isNot(contains("eqmain.background")));
    expect(shown, isNot(contains("eqmain.presets")));
    expect(shown, contains("main.background"));
    expect(classicArtWindows({off}), {
      ClassicWindow.main,
      ClassicWindow.playlist,
    });
  });

  test("every sprite of a part is found by its name", () {
    expect(classicArtPartOf("cbuttons.play.pressed")?.id, "cbuttons.play");
    expect(classicArtPartOf("nums_ex.digit.0")?.id, "numbers.digit.0");
    expect(classicArtPartOf("volume.track.first")?.id, "volume.track.first");
  });

  test("placements stay inside the canvas and their pictures apart", () {
    final used = <String, ClassicArtPlacement>{};
    for (final part in classicArtParts) {
      for (final p in part.placements) {
        expect(p.atX + p.tileWidth, lessThanOrEqualTo(classicArtWidth));
        expect(p.atY + p.tileHeight, lessThanOrEqualTo(classicArtHeight));
        for (var y = p.y; y < p.y + p.height; y++) {
          for (var x = p.x; x < p.x + p.width; x++) {
            final key = "${p.sheet} $x $y";
            expect(used[key], isNull, reason: "$key of ${part.id}");
            used[key] = p;
          }
        }
      }
    }
  });
}
