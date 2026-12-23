import "package:amped_cursor/amped_cursor.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/bitmap_editor.dart";
import "package:amped_skin_studio/src/graphics/window_state.dart";
import "package:amped_skin_studio/src/graphics/window_view.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

SkinStudioController _classic() => SkinStudioController(
  SkinProject.blank(SkinKind.classic, "C"),
);

SkinStudioController _modern() {
  final picture = BitmapDocument.filled(16, 16, 0xFF000000, isPng: true);
  return SkinStudioController(
    sampleProject()
      ..files.write("art/a.png", picture.encode())
      ..files.writeText(
        "skin.xml",
        '<WasabiXML>\n<bitmap id="play" file="art/a.png" x="0" y="0" w="4" '
            'h="4"/>\n<button image="play"/>\n</WasabiXML>\n',
      ),
  );
}

void main() {
  test("a modern picture's parts, and the XML that cuts them", () {
    final c = _modern();
    addTearDown(c.dispose);
    expect(c.regionsOf("art/a.png").map((s) => (s.id, s.w)), [("play", 4)]);
    c.open("skin.xml");
    c.followCaret("skin.xml", c.textOf("skin.xml").indexOf("<button") + 2);
    expect(c.linkedRegion("art/a.png"), "play");
    // Over to the picture, and back to the element that cuts it.
    c.toggleGraphics();
    expect(c.activePath, "art/a.png");
    c.toggleGraphics();
    expect(c.activePath, "skin.xml");
    expect((c.reveal!.line, c.reveal!.column), (2, 1));
    expect(c.showSource("art/a.png", "nothing"), isFalse);
  });

  testWidgets("a click on a part picks it, and it can be shown in XML", (
    tester,
  ) async {
    final c = _modern();
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c.open("art/a.png");
    await tester.pumpAndSettle();
    await tester.tap(toolButton("Select"));
    await tester.pump();
    final canvas = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.size == const Size(64, 64),
    );
    await tester.tapAt(tester.getTopLeft(canvas) + const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(c.linkedRegion("art/a.png"), "play");
    await tester.tap(find.byTooltip("Show in XML"));
    await tester.pumpAndSettle();
    expect(c.activePath, "skin.xml");
  });

  testWidgets("a classic bitmap is shown beside its window, and a tap on the "
      "window picks the part's bitmap", (tester) async {
    final c = _classic();
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c.open("cbuttons.bmp");
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip("Show the window"));
    await tester.pumpAndSettle();
    final view = find.byType(ClassicWindowView);
    expect(view, findsOneWidget);
    final window = find.descendant(
      of: view,
      matching: find.byType(CustomPaint),
    );
    // The title bar, which is on another bitmap.
    await tester.tapAt(tester.getTopLeft(window.last) + const Offset(20, 10));
    await tester.pumpAndSettle();
    expect(c.activePath, "titlebar.bmp");
    expect(c.linkedRegion("titlebar.bmp"), "titlebar.active");
    expect(find.byType(BitmapEditor), findsOneWidget);
  });

  test("the windows of a bitmap and what is drawn where", () {
    expect(windowsOf("cbuttons"), [ClassicWindow.main]);
    expect(windowsOf("text"), isEmpty);
    final parts = windowParts(
      ClassicWindow.main,
      has: (_) => false,
      title: "a?",
    );
    String? at(int x, int y) => ClassicWindowView.spriteAt(parts, x, y)?.id;
    expect(at(40, 90), "cbuttons.play");
    // With a song loaded and stopped: the digits, the title and the lights,
    // the seek thumb at the start and the playlist button lit.
    expect(at(49, 27), "numbers.digit.0");
    expect(at(112, 28), "text.glyphs");
    expect(at(17, 73), "posbar.thumb");
    expect(at(243, 59), "shufrep.playlist.on");
    expect(at(900, 0), isNull);
  });

  test("a cursor frame's layers are kept in the project file", () {
    final project = sampleProject()
      ..files.write(
        "cursors/a.ani",
        writeAni(
          AnimatedCursor.uniform([
            CursorFrame.single(CursorImage.blank(8, 8)),
            CursorFrame.single(CursorImage.blank(8, 8)),
          ]),
        ),
      );
    final c = SkinStudioController(project);
    addTearDown(c.dispose);
    final cursor = c.cursorFor("cursors/a.ani")!;
    cursor.selected = 1;
    cursor.art.picture
      ..addLayer("Top")
      ..beginStep()
      ..setPixel(1, 1, 0xFFFF0000);
    c.commit("cursors/a.ani");
    expect(c.isDirty("cursors/a.ani"), isTrue);
    final saved = SkinStudioFile.decode(c.snapshot().encode())!;
    expect(saved.layers.keys, ["cursors/a.ani#1"]);
    final again = SkinStudioController(saved.project, restore: saved);
    addTearDown(again.dispose);
    final back = again.cursorFor("cursors/a.ani")!;
    expect(back.artAt(0).picture.layers, hasLength(1));
    expect(back.artAt(1).picture.layers, hasLength(2));
    expect(back.artAt(1).picture.pixel(1, 1), 0xFFFF0000);
    // A copy of the frame keeps them.
    back.selected = 1;
    back.duplicate();
    expect(back.art.picture.layers, hasLength(2));
    // Saved as they are, the file is not unsaved after a change undone.
    c.markSaved();
    cursor.art.picture
      ..beginStep()
      ..setPixel(2, 2, 0xFF00FF00);
    c.commit("cursors/a.ani");
    cursor.art.picture.undo();
    c.commit("cursors/a.ani");
    expect(c.isDirty("cursors/a.ani"), isFalse);
  });
}
