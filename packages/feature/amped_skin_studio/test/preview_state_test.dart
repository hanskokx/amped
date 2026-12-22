import "dart:io";

import "package:amped_classic_skin/amped_classic_skin.dart" show decodeBmp;
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/window_view.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

SkinStudioController _bundled() {
  final open = SkinProject.openArchive(
    File(
      "../../core/amped_classic_skin/assets/skins/Amped-Classic.wsz",
    ).readAsBytesSync(),
  );
  return SkinStudioController((open as SkinOpened).project);
}

void main() {
  test("every bitmap of the bundled skin opens, run-length ones too", () {
    final c = _bundled();
    addTearDown(c.dispose);
    final unreadable = [
      for (final path in c.project.files.paths)
        if (path.toLowerCase().endsWith(".bmp") && c.bitmapFor(path) == null)
          path,
    ];
    expect(unreadable, isEmpty);
    expect(c.bitmapFor(c.sheetPath("cbuttons")!)!.width, 136);
  });

  test("a saved bitmap is one the player reads", () {
    final bytes = BitmapDocument.filled(3, 2, 0xFF102030).encode();
    // No compression: the player reads no other 24-bit bitmap it saved.
    expect(bytes[30], 0);
    final read = decodeBmp(bytes);
    expect((read.width, read.height), (3, 2));
    expect(read.rgba.take(4), [0x10, 0x20, 0x30, 0xFF]);
  });

  test("the playlist's right side stops at the frame", () {
    final side = classicSprite("pledit.side.right")!;
    final right = ClassicWindow.playlist.elements
        .where((e) => e.image == side.id)
        .map((e) => e.x + side.w);
    expect(right, everyElement(ClassicWindow.playlist.width));
  });

  testWidgets("the Preview button opens and closes its panel", (tester) async {
    final c = _bundled();
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    final button = find.byTooltip("Preview pane").first;
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byType(ClassicWindowView), findsOneWidget);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byType(ClassicWindowView), findsNothing);
  });
}
