import "dart:typed_data";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/sprites_panel.dart";
import "package:amped_skin_studio/src/graphics/window_art.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

const int _red = 0xFFFF0000;

SkinStudioController _classic() => SkinStudioController(
  SkinProject.blank(SkinKind.classic, "C"),
);

BitmapDocument _art(SkinStudioController c) =>
    c.bitmapFor(StudioPanel.windows.tabId)!;

// Fills the whole picture, as a photo laid across the windows does.
void _cover(SkinStudioController c, [int color = _red]) {
  _art(c)
    ..beginStep()
    ..fill(0, 0, color);
  c.commit(StudioPanel.windows.tabId);
}

int _pixel(SkinStudioController c, String sheet, int x, int y) =>
    BitmapDocument.decode(
      "$sheet.bmp",
      c.project.files.read(c.sheetPath(sheet)!)!,
    )!.pixel(x, y);

void main() {
  test("art goes to a window's background and its sprites", () {
    final c = _classic();
    addTearDown(c.dispose);
    final thumb = _pixel(c, "posbar", 250, 2);
    _cover(c);
    expect(_pixel(c, "main", 100, 100), _red);
    expect(_pixel(c, "eqmain", 100, 100), _red);
    expect(_pixel(c, "cbuttons", 30, 5), _red);
    // Shared pieces keep their pictures.
    expect(_pixel(c, "posbar", 250, 2), thumb);
    expect(c.isDirty(StudioPanel.windows.tabId), isTrue);
    expect(c.isDirty(c.sheetPath("main")!), isTrue);
  });

  test("a pressed sprite is darker and a lit one lighter", () {
    final c = _classic();
    addTearDown(c.dispose);
    _cover(c);
    expect(_pixel(c, "cbuttons", 30, 23), 0xFFBF0000);
    expect(_pixel(c, "shufrep", 30, 35), 0xFFFF4D4D);
  });

  test("a sprite switched off gets its own pictures back", () {
    final c = _classic();
    addTearDown(c.dispose);
    final play = _pixel(c, "cbuttons", 30, 5);
    final previous = _pixel(c, "cbuttons", 5, 5);
    _cover(c);
    c.setArtParts({"cbuttons.play"}, on: false);
    expect(_pixel(c, "cbuttons", 30, 5), play);
    expect(_pixel(c, "cbuttons", 5, 5), isNot(previous));
    c.setArtParts({"cbuttons.play"}, on: true);
    expect(_pixel(c, "cbuttons", 30, 5), _red);
  });

  test("a window switched off keeps its own pictures", () {
    final c = _classic();
    addTearDown(c.dispose);
    final background = _pixel(c, "eqmain", 100, 100);
    final play = _pixel(c, "cbuttons", 30, 5);
    _cover(c);
    c
      ..setArtParts({"cbuttons.play"}, on: false)
      ..setArtWindow(ClassicWindow.eq, on: false);
    expect(_pixel(c, "eqmain", 100, 100), background);
    expect(_pixel(c, "main", 100, 100), _red);
    // The main window off and on again keeps what was chosen in it.
    c.setArtWindow(ClassicWindow.main, on: false);
    expect(c.artChosen, isNot(contains("cbuttons.play")));
    c.setArtWindow(ClassicWindow.main, on: true);
    expect(_pixel(c, "cbuttons", 30, 5), play);
    expect(_pixel(c, "main", 100, 100), _red);
  });

  test("a classic skin with no file open starts on its windows", () {
    final classic = _classic()..openStartingView();
    addTearDown(classic.dispose);
    expect(classic.activePath, StudioPanel.windows.tabId);
    expect(classic.hasUnsavedChanges, isFalse);
    final open = _classic()
      ..open("main.bmp")
      ..openStartingView();
    addTearDown(open.dispose);
    expect(open.activePath, "main.bmp");
    final modern = SkinStudioController(sampleProject())..openStartingView();
    addTearDown(modern.dispose);
    expect(modern.activePath, isNull);
  });

  test("undo takes the art back out of the bitmaps", () {
    final c = _classic();
    addTearDown(c.dispose);
    final before = c.project.files.read(c.sheetPath("main")!);
    _cover(c);
    _art(c).undo();
    c.commit(StudioPanel.windows.tabId);
    expect(c.project.files.read(c.sheetPath("main")!), before);
    expect(c.hasUnsavedChanges, isFalse);
  });

  test("the art and the switches are kept in the project file", () {
    final c = _classic();
    addTearDown(c.dispose);
    final original = _pixel(c, "main", 100, 100);
    _cover(c);
    c.setArtParts({"cbuttons.play"}, on: false);
    final file = SkinStudioFile.decode(c.snapshot().encode())!;
    final again = SkinStudioController(file.project, restore: file);
    addTearDown(again.dispose);
    expect(again.artShown, isNot(contains("cbuttons.play")));
    expect(_art(again).pixel(100, 100), _red);
    // Taking the art away finds the bitmap as it was.
    _art(again).undo();
    _art(again)
      ..beginStep()
      ..fill(0, 0, 0);
    again.commit(StudioPanel.windows.tabId);
    expect(_pixel(again, "main", 100, 100), original);
  });

  test("half clear art lets a sprite's picture through", () {
    final art = BitmapDocument.filled(
      classicArtWidth,
      classicArtHeight,
      0x80FF0000,
      isPng: true,
    );
    final response = ArtResponse(art);
    expect(response.over(0, 0xFF0000FF), 0xFF80007F);
    expect(response.hidden(0), closeTo(0.5, 0.01));
  });

  test("the windows are drawn over the art where a part is off", () {
    final sheet = BitmapDocument.filled(400, 500, 0xFF00FF00);
    final around = windowsAround(
      (_) => sheet,
      shown: classicArtShown(const {}),
      listColor: 0xFF000000,
    );
    int cover(int x, int y) => around.cover[y * classicArtWidth + x];
    expect(cover(100, 100), 0);
    expect(cover(100, 232 + 100), 0xFF000000);
    // The thumb of the seek bar is shared, so off.
    expect(cover(17, 75), 0xFF00FF00);
    expect(around.backdrop, everyElement(isA<int>()));
    expect(around.backdrop.length, Uint32List(classicArtWidth * 464).length);
  });

  testWidgets("the windows are opened from the drawing of a bitmap, drawn on, "
      "and their sprites switched off", (tester) async {
    final c = _classic();
    addTearDown(c.dispose);
    final play = _pixel(c, "cbuttons", 30, 5);
    await pumpStudio(tester, c, FakeHost());
    c.open("cbuttons.bmp");
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip("Edit windows together"));
    await tester.pumpAndSettle();
    expect(c.activePath, StudioPanel.windows.tabId);
    expect(find.byType(SpritesPanel), findsOneWidget);
    _cover(c);
    await tester.pumpAndSettle();
    final row = find.text("Cbuttons · play");
    await tester.scrollUntilVisible(
      row,
      100,
      scrollable: find.descendant(
        of: find.byType(SpritesPanel),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(c.artShown, isNot(contains("cbuttons.play")));
    expect(_pixel(c, "cbuttons", 30, 5), play);
    expect(tester.takeException(), isNull);
  });
}
