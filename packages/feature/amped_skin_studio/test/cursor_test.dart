import "dart:typed_data";

import "package:amped_cursor/amped_cursor.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/cursor_editor.dart";
import "package:flutter_test/flutter_test.dart";
import "package:image/image.dart" as img;

import "support.dart";

Uint8List _png(int size) => cursorImageToPng(CursorImage.blank(size, size));

Uint8List _strip(int width, int height) =>
    img.encodePng(img.Image(width: width, height: height, numChannels: 4));

Uint8List _gif() {
  final gif = img.Image(width: 8, height: 8)..frameDuration = 500;
  gif.addFrame(img.Image(width: 8, height: 8)..frameDuration = 0);
  return img.encodeGif(gif);
}

SkinProject _classic() => SkinProject(kind: SkinKind.classic, name: "Old");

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
      expect(still.importImages([_png(48)]), isTrue);
      expect(still.art.picture.width, 48);
      expect(still.importImages([]), isTrue);
      expect(still.importImages([Uint8List(3)]), isFalse);
      final moving = CursorDocument.decode(
        "a.ani",
        CursorDocument.blankBytes("a.ani"),
      )!;
      expect(moving.importImages([_png(8), _png(8)]), isTrue);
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
    await tester.tap(toolButton("Cursors"));
    await tester.pump();
    expect(find.text("Not in the skin"), findsWidgets);
    await tester.tap(find.text("normal.cur"));
    await tester.pump();
    expect(find.byType(CursorEditor), findsOneWidget);
    await zoomTo4(tester);
    await tester.ensureVisible(toolButton("Set hotspot"));
    await tester.pump();
    await tester.tap(toolButton("Set hotspot"));
    await tester.pump();
    final origin = tester.getTopLeft(find.bySemanticsLabel("Drawing area"));
    await tester.tapAt(origin + const Offset(14, 18));
    await tester.pump();
    expect(find.text("Hotspot 3, 4"), findsOneWidget);
    await tester.tap(find.byTooltip("Import PNG or GIF"));
    await tester.pump();
    await tester.tap(find.byTooltip("Make animated"));
    await tester.pump();
    expect(c.activePath, "normal.ani");
    await tester.tap(find.byTooltip("Duplicate frame"));
    await tester.pump();
    await tester.tap(find.byTooltip("Onion skin"));
    await tester.tap(find.byTooltip("Move frame earlier"));
    await tester.pump();
    await tester.tap(find.byTooltip("Move frame later"));
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(PlatformTextFormField, "6"),
      "30",
    );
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
    await tester.tap(find.byTooltip("Import PNG or GIF"));
    await tester.pump();
    expect(find.textContaining("can’t be used"), findsOneWidget);
  });

  testWidgets("makes a new cursor file in a modern skin", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.tap(toolButton("Cursors"));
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

  test("imports a GIF with its times and a sprite strip", () {
    final doc = CursorDocument.decode(
      "a.ani",
      CursorDocument.blankBytes("a.ani"),
    )!;
    expect(doc.importImages([_gif()]), isTrue);
    expect(doc.length, 3);
    expect(doc.jiffiesAt(1), 30);
    expect(doc.jiffiesAt(2), CursorDocument.defaultJiffies);
    expect(doc.importStrip(_strip(24, 8)), isTrue);
    expect(doc.length, 6);
    expect(doc.importStrip(_strip(8, 16)), isTrue);
    expect(doc.length, 8);
    expect(doc.importStrip(_strip(20, 8)), isFalse);
    expect(doc.importStrip(Uint8List(2)), isFalse);
    expect(doc.importImages([Uint8List.fromList("GIF89a".codeUnits)]), isFalse);
  });

  test("names a modern skin's cursors in its XML", () {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    c.createCursor("cursors/hand.cur");
    expect(c.textOf("skin.xml"), contains('file="cursors/hand.cur"'));
    c.createCursor("cursors/second.cur");
    expect(c.textOf("skin.xml"), contains('id="second"'));
    c.animateCursor("cursors/hand.cur");
    expect(c.textOf("skin.xml"), contains('file="cursors/hand.ani"'));
    expect(c.textOf("skin.xml"), isNot(contains("hand.cur")));
  });

  test("assigns an outside file to a classic slot", () {
    final c = SkinStudioController(_classic());
    addTearDown(c.dispose);
    c.createCursor("normal.ani");
    final still = CursorDocument.blankBytes("x.cur");
    expect(c.importCursor("normal", "mine.cur", Uint8List(3)), isFalse);
    expect(c.importCursor("normal", "mine.cur", still), isTrue);
    expect(c.project.files.resolve("normal.ani"), isNull);
    expect(c.openPaths, ["normal.cur"]);
  });

  testWidgets("draws a line and a rectangle", (tester) async {
    final c = SkinStudioController(_classic())..createCursor("normal.cur");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    await zoomTo4(tester);
    final origin = tester.getTopLeft(find.bySemanticsLabel("Drawing area"));
    await tester.ensureVisible(toolButton("Rectangle"));
    await tester.pump();
    await tester.longPress(toolButton("Rectangle"));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel("Line").last);
    await tester.pumpAndSettle();
    await tester.dragFrom(origin + const Offset(2, 2), const Offset(40, 0));
    await tester.pump();
    final picture = c.cursorFor("normal.cur")!.art.picture;
    expect(picture.pixel(10, 0), 0xFF000000);
    await tester.longPress(toolButton("Line"));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel("Rectangle").last);
    await tester.pumpAndSettle();
    await tester.dragFrom(origin + const Offset(2, 22), const Offset(40, 40));
    await tester.pump();
    expect(picture.pixel(0, 5), 0xFF000000);
    expect(picture.pixel(5, 10), 0);
  });

  testWidgets("imports a cursor file from the panel", (tester) async {
    final host = FakeHost()..cursor = ("/tmp/pointer.cur", Uint8List(2));
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, host);
    await tester.tap(toolButton("Cursors"));
    await tester.pump();
    await tester.tap(find.text("Import cursor file"));
    await tester.pump();
    expect(find.textContaining("isn’t a cursor"), findsOneWidget);
    host.cursor = ("/tmp/pointer.cur", CursorDocument.blankBytes("p.cur"));
    await tester.tap(find.text("Import cursor file"));
    await tester.pump();
    expect(c.activePath, "cursors/pointer.cur");
  });

  test("sets and clears a cursor attribute, leaving the rest", () {
    const xml =
        '<a>\n<!-- <layer id="no"/> -->\n'
        '<layer id="x"  cursor=\'old\' />\n<button id="y">\n</a>';
    final files = SkinFiles()..writeText("skin.xml", xml);
    final targets = skinCursorTargets(files);
    expect([for (final t in targets) t.id], ["x", "y"]);
    expect(targets.first.cursor, "old");
    final set = withSkinCursor(xml, targets.first.index, "new");
    expect(set, contains('<layer id="x" cursor="new" />'));
    expect(set, contains('<!-- <layer id="no"/> -->'));
    expect(
      withSkinCursor(xml, targets.last.index, "new"),
      contains('<button id="y" cursor="new">'),
    );
    expect(
      withSkinCursor(xml, targets.first.index, null),
      contains('<layer id="x" />'),
    );
    expect(withSkinCursor(xml, 99, "new"), xml);
  });

  testWidgets("picks where a modern skin's cursor is used", (tester) async {
    final project = sampleProject()
      ..files.writeText(
        "extra.xml",
        '<WasabiXML><button id="play"/></WasabiXML>',
      )
      // A file brought in without an element of its own.
      ..files.write("cursors/hand.cur", CursorDocument.blankBytes("h.cur"));
    final c = SkinStudioController(project);
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.tap(toolButton("Cursors"));
    await tester.pump();
    await tester.tap(find.byTooltip("Choose where it’s used"));
    await tester.pump();
    await tester.tap(find.text("play"));
    await tester.pump();
    expect(c.textOf("extra.xml"), contains('cursor="hand"'));
    expect(c.textOf("skin.xml"), contains('file="cursors/hand.cur"'));
    await tester.tap(find.text("play"));
    await tester.pump();
    expect(c.textOf("extra.xml"), isNot(contains("cursor=")));
    await tester.tap(find.byTooltip("Choose where it’s used"));
    await tester.pump();
    expect(find.text("play"), findsNothing);
  });
}
