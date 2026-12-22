import "dart:typed_data";

import "package:amped_cursor/amped_cursor.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/cursor_editor.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

Uint8List _png(int size) => cursorImageToPng(CursorImage.blank(size, size));

SkinProject _classic() => SkinProject.blank(SkinKind.classic, "Old");

void main() {
  group("CursorDocument", () {
    test("reads and writes a still cursor, moving the hotspot", () {
      final two = CursorFrame([
        CursorImage.blank(16, 16),
        CursorImage.blank(32, 32),
      ]);
      final doc = CursorDocument.decode("a.CUR", writeCur(two))!;
      doc.setHotspot(10, 40);
      final read =
          (readCur(doc.encode()) as CursorReadSucceeded<CursorFrame>).value;
      expect(read.largest.hotspotX, 10);
      expect(read.largest.hotspotY, 31);
      expect(read.closestTo(16).hotspotX, 5);
      expect(doc.canAdd, isFalse);
    });

    test("edits, times and undoes the frames of an animated one", () {
      final doc = CursorDocument.decode(
        "a.ani",
        CursorDocument.blankBytes("a.ani"),
      )!;
      doc
        ..duplicate()
        ..art.picture.setPixel(0, 0, 0xFFFF0000);
      doc
        ..setJiffies(12)
        ..move(-1);
      expect(doc.length, 2);
      expect(doc.selected, 0);
      expect(doc.jiffiesAt(0), 12);
      final read =
          (readAni(doc.encode()) as CursorReadSucceeded<AnimatedCursor>).value;
      expect(read.steps.first.jiffies, 12);
      expect(read.frames, hasLength(2));
      doc.remove();
      expect(doc.length, 1);
      doc
        ..remove()
        ..move(5)
        ..setJiffies(0);
      expect(doc.length, 1);
      doc.undo();
      expect(doc.length, 2);
    });

    test("keeps a frame shared by two steps shared", () {
      final frame = CursorFrame.single(CursorImage.blank(8, 8));
      final bytes = writeAni(
        AnimatedCursor(
          frames: [frame],
          steps: const [CursorStep(0, 3), CursorStep(0, 9)],
        ),
      );
      final doc = CursorDocument.decode("a.ani", bytes)!;
      final read =
          (readAni(doc.encode()) as CursorReadSucceeded<AnimatedCursor>).value;
      expect(read.frames, hasLength(1));
      expect(read.steps, hasLength(2));
    });

    test("imports pictures", () {
      final still = CursorDocument.decode(
        "a.cur",
        CursorDocument.blankBytes("a.cur"),
      )!;
      expect(still.importPngs([_png(48)]), isTrue);
      expect(still.art.picture.width, 48);
      expect(still.importPngs([]), isTrue);
      expect(still.importPngs([Uint8List(3)]), isFalse);
      final moving = CursorDocument.decode(
        "a.ani",
        CursorDocument.blankBytes("a.ani"),
      )!;
      expect(moving.importPngs([_png(8), _png(8)]), isTrue);
      expect(moving.length, 3);
    });

    test("reads nothing else", () {
      expect(CursorDocument.decode("a.cur", Uint8List(4)), isNull);
      expect(CursorDocument.decode("a.ani", Uint8List(4)), isNull);
      expect(CursorDocument.decode("a.bmp", Uint8List(4)), isNull);
    });
  });

  test("the controller creates, animates and saves cursors", () {
    final c = SkinStudioController(_classic());
    addTearDown(c.dispose);
    c.createCursor("normal.cur");
    expect(c.activePath, "normal.cur");
    expect(c.isDirty("normal.cur"), isTrue);
    c.createCursor("normal.cur");
    c.animateCursor("normal.cur");
    expect(c.activePath, "normal.ani");
    c.animateCursor("normal.cur");
    c.animateCursor("normal.ani");
    c.markSaved();
    final doc = c.cursorFor("normal.cur")!..setHotspot(1, 1);
    c.commit("normal.cur");
    expect(c.isDirty("normal.cur"), isTrue);
    doc.setHotspot(0, 0);
    c.commit("normal.cur");
    expect(c.hasUnsavedChanges, isFalse);
    c.toggleGraphics();
  });

  testWidgets("lists the classic slots and edits a new animated cursor", (
    tester,
  ) async {
    final c = SkinStudioController(_classic());
    addTearDown(c.dispose);
    final host = FakeHost()..images = [_png(32)];
    await pumpStudio(tester, c, host);
    await tester.tap(find.byTooltip("Cursors"));
    await tester.pump();
    expect(find.text("Not in the skin"), findsWidgets);
    await tester.tap(find.text("normal.cur"));
    await tester.pump();
    expect(find.byType(CursorEditor), findsOneWidget);
    await tester.tap(find.byTooltip("Set hotspot"));
    await tester.pump();
    final origin = tester.getTopLeft(find.bySemanticsLabel("Drawing area"));
    await tester.tapAt(origin + const Offset(14, 18));
    await tester.pump();
    expect(find.text("Hotspot 3, 4"), findsOneWidget);
    await tester.tap(find.text("Import PNG"));
    await tester.pump();
    await tester.tap(find.text("Make animated"));
    await tester.pump();
    expect(c.activePath, "normal.ani");
    await tester.tap(find.byTooltip("Duplicate frame"));
    await tester.pump();
    await tester.tap(find.byTooltip("Show previous frame"));
    await tester.tap(find.byTooltip("Move frame earlier"));
    await tester.pump();
    await tester.tap(find.byTooltip("Move frame later"));
    await tester.pump();
    await tester.enterText(find.widgetWithText(TextFormField, "6"), "30");
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(seconds: 1));
    expect(c.cursorFor("normal.ani")!.jiffiesAt(1), 30);
    await tester.tap(find.byTooltip("Frame 1"));
    await tester.pump();
    await tester.tap(find.byTooltip("Remove frame"));
    await tester.pump();
    await tester.tap(find.byTooltip("Undo frame change"));
    await tester.pump();
    host.images = [Uint8List(3)];
    await tester.tap(find.text("Import PNG"));
    await tester.pump();
    expect(find.textContaining("can’t be used"), findsOneWidget);
  });

  testWidgets("makes a new cursor file in a modern skin", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.tap(find.byTooltip("Cursors"));
    await tester.pump();
    await tester.tap(find.text("New cursor"));
    await tester.pump();
    await tester.tap(find.text("New cursor"));
    await tester.pump();
    expect(c.openPaths, ["cursors/cursor1.cur", "cursors/cursor2.cur"]);
    await tester.tap(find.text("cursors/cursor1.cur"));
    await tester.pump();
    expect(c.activePath, "cursors/cursor1.cur");
  });
}
