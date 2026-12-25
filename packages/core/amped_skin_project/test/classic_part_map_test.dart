import "package:amped_skin_project/amped_skin_project.dart";
import "package:test/test.dart";

void main() {
  (int, int, int, int) place(String sheet, String id) {
    final s = classicSpots(sheet).firstWhere((s) => s.id == id);
    return (s.x, s.y, s.w, s.h);
  }

  test("the main window's places, from the layout and from code", () {
    expect(place("main", "main.time"), (36, 26, 63, 13));
    expect(place("main", "main.title"), (111, 27, 154, 6));
    expect(place("main", "main.Play"), (39, 88, 23, 18));
    expect(place("main", "main.Volume"), (107, 57, 68, 13));
    expect(
      classicSpots("main").map((s) => s.id),
      isNot(contains("main.Background")),
    );
  });

  test("every place is on its bitmap", () {
    for (final sheet in ["main", "eqmain", "pledit"]) {
      final size = classicSheet(sheet)!;
      for (final s in classicSpots(sheet)) {
        expect(s.sheet, sheet);
        expect(s.x + s.w, lessThanOrEqualTo(size.width), reason: s.id);
        expect(s.y + s.h, lessThanOrEqualTo(size.height), reason: s.id);
      }
    }
  });

  test("other bitmaps have nothing drawn over them", () {
    expect(classicSpots("cbuttons"), isEmpty);
  });
}
