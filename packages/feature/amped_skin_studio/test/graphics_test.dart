import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/bitmap_editor.dart";
import "package:amped_skin_studio/src/graphics/color_picker.dart";
import "package:amped_skin_studio/src/graphics/paint_state.dart";
import "package:amped_skin_studio/src/panels/convert_panel.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:image/image.dart" as img;
import "package:material_ui/material_ui.dart";

import "support.dart";

const _black = 0xFF000000;
const _white = 0xFFFFFFFF;
const _red = 0xFFFF0000;

Uint8List _bmp(int w, int h) => BitmapDocument.filled(w, h, _white).encode();

SkinProject _classic() => SkinProject(kind: SkinKind.classic, name: "Old")
  ..files.write("main.bmp", _bmp(275, 116))
  ..files.writeText("notes.txt", "hi");

void main() {
  group("BitmapDocument", () {
    test("draws, undoes and redoes a step as one", () {
      final doc = BitmapDocument.filled(4, 4, _white)
        ..beginStep()
        ..line(0, 0, 3, 3, _red);
      expect(doc.pixel(2, 2), _red);
      doc.undo();
      expect(doc.pixel(2, 2), _white);
      doc.redo();
      expect(doc.pixel(2, 2), _red);
      doc
        ..undo()
        ..beginStep();
      expect(doc.canRedo, isFalse);
    });

    test("fills only the connected area", () {
      final doc = BitmapDocument.filled(3, 3, _white)
        ..line(1, 0, 1, 2, _black)
        ..fill(0, 0, _red)
        ..fill(9, 9, _red)
        ..fill(0, 0, _red);
      expect(doc.pixel(0, 2), _red);
      expect(doc.pixel(2, 0), _white);
    });

    test("copies and pastes, leaving out what hangs over", () {
      final doc = BitmapDocument.filled(3, 3, _white)..setPixel(0, 0, _red);
      final patch = doc.copy(PixelRect.between(1, 1, 0, 0))!;
      expect((patch.width, patch.height), (2, 2));
      doc.paste(patch, 2, 2);
      expect(doc.pixel(2, 2), _red);
      expect(doc.copy(const PixelRect(5, 5, 1, 1)), isNull);
    });

    test("keeps transparency in a png and none in a bmp", () {
      final png = BitmapDocument.filled(2, 1, _white, isPng: true)
        ..setPixel(0, 0, 0);
      final back = BitmapDocument.decode("a.PNG", png.encode())!;
      expect(back.pixel(0, 0), 0);
      final bmp = BitmapDocument.filled(2, 1, _white)..setPixel(0, 0, 0);
      expect(bmp.pixel(0, 0), _black);
      final read = BitmapDocument.decode("a.bmp", bmp.encode())!;
      expect(read.pixel(0, 0), _black);
      expect(read.pixel(1, 0), _white);
      expect(img.decodeBmp(bmp.encode())!.numChannels, 3);
    });

    test("reads nothing else", () {
      expect(BitmapDocument.decode("a.gif", _bmp(1, 1)), isNull);
      expect(
        BitmapDocument.decode("a.bmp", Uint8List.fromList([1, 2, 3])),
        isNull,
      );
    });

    test("lists colors by use", () {
      final doc = BitmapDocument.filled(3, 1, _white)..setPixel(0, 0, _red);
      expect(doc.palette(), [_white, _red]);
    });
  });

  group("controller", () {
    test("a drawn bitmap is unsaved until drawn back or saved", () {
      final project = _classic();
      final before = project.files.read("main.bmp");
      final c = SkinStudioController(project);
      addTearDown(c.dispose);
      final doc = c.bitmapFor("main.bmp")!;
      doc
        ..beginStep()
        ..setPixel(0, 0, _red);
      c.commit("main.bmp");
      expect(c.isDirty("main.bmp"), isTrue);
      doc.undo();
      c.commit("main.bmp");
      expect(c.hasUnsavedChanges, isFalse);
      expect(project.files.read("main.bmp"), before);
      doc.redo();
      c
        ..commit("main.bmp")
        ..markSaved();
      expect(c.hasUnsavedChanges, isFalse);
      expect(c.bitmapFor("notes.txt"), isNull);
      expect(c.bitmapFor("gone.bmp"), isNull);
    });

    test("a new project from a conversion is unsaved", () {
      final c = SkinStudioController(_classic(), unsaved: true);
      addTearDown(c.dispose);
      expect(c.hasUnsavedChanges, isTrue);
      expect(c.unsavedCount, 2);
      c.markSaved();
      expect(c.hasUnsavedChanges, isFalse);
    });

    test("switches between the image and the code", () {
      final c = SkinStudioController(_classic());
      addTearDown(c.dispose);
      c.toggleGraphics();
      expect(c.activePath, "main.bmp");
      c.toggleGraphics();
      expect(c.activePath, "notes.txt");
      c.toggleGraphics();
      expect(c.activePath, "main.bmp");
    });
  });

  group("studio", () {
    testWidgets("draws on a classic bitmap with every tool", (tester) async {
      final c = SkinStudioController(_classic())..open("main.bmp");
      addTearDown(c.dispose);
      await pumpStudio(tester, c, FakeHost());
      // Room to open at four times the size.
      tester.view.physicalSize = const Size(2600, 1400);
      await tester.pumpAndSettle();
      final canvas = find.bySemanticsLabel("Drawing area");
      final origin = tester.getTopLeft(canvas);
      final doc = c.bitmapFor("main.bmp")!;
      Offset at(int x, int y) => origin + Offset(x * 4 + 2, y * 4 + 2);
      Future<void> pick(String tooltip) async {
        final button = find.byTooltip(tooltip);
        final found = button.evaluate().isEmpty ? toolButton(tooltip) : button;
        // The rail scrolls where the pane is short.
        await tester.ensureVisible(found);
        await tester.pump();
        await tester.tap(found);
        await tester.pump();
      }

      await tester.enterText(
        find.descendant(
          of: find.byType(ColorPicker),
          matching: find.byType(EditableText).first,
        ),
        "ff0000",
      );
      await tester.dragFrom(at(1, 1), const Offset(20, 0));
      await tester.pump();
      expect(doc.pixel(1, 1), _red);
      expect(c.isDirty("main.bmp"), isTrue);
      await pick("Undo");
      expect(doc.pixel(1, 1), _white);
      await pick("Redo");
      await pick("Eraser");
      await tester.tapAt(at(1, 1));
      // Erasing an opaque picture leaves the background color.
      expect(doc.pixel(1, 1), c.paint.background);
      await pick("Pick color");
      await tester.tapAt(at(2, 1));
      c.paint.tool = PaintTool.fill;
      await tester.pump();
      await tester.tapAt(at(30, 10));
      expect(doc.pixel(200, 100), _red);
      await pick("Select");
      await tester.dragFrom(at(0, 0), const Offset(12, 12));
      await tester.pump();
      await pick("Copy selection");
      expect(c.clipboard, isNotNull);
      await pick("Paste");
      await pickView(tester, "Pixel grid");
      await pickView(tester, "Part map");
      await pick("Zoom in");
      await pick("Zoom out");
      expect(find.text("4×"), findsOneWidget);

      // The picked part is named beside the zoom.
      c.pickRegion("main.bmp", "main.background");
      await tester.pumpAndSettle();
      expect(find.text("Main · background"), findsOneWidget);

      for (final key in [
        LogicalKeyboardKey.keyZ,
        LogicalKeyboardKey.keyC,
        LogicalKeyboardKey.keyV,
      ]) {
        await tester.tapAt(at(3, 3));
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(key);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      }
      await tester.pump();
      expect(find.byType(BitmapEditor), findsOneWidget);
    });

    testWidgets("asks before converting and hands over the new skin", (
      tester,
    ) async {
      final host = FakeHost();
      final c = SkinStudioController(_classic());
      addTearDown(c.dispose);
      await pumpStudio(tester, c, host);
      await pickMenu(tester, "File", ["Make modern skin"]);
      await tester.pump();
      expect(find.text("Change the kind of skin?"), findsOneWidget);
      await tester.tap(find.text("Cancel"));
      await tester.pump();
      expect(host.adopted, isEmpty);
      await pickMenu(tester, "File", ["Make modern skin"]);
      await tester.pump();
      await tester.tap(find.text("Convert"));
      await tester.pump();
      expect(host.adopted.single.kind, SkinKind.modern);
    });

    testWidgets("says why a modern skin cannot become classic", (
      tester,
    ) async {
      final host = FakeHost();
      final c = SkinStudioController(sampleProject());
      addTearDown(c.dispose);
      await pumpStudio(tester, c, host);
      await pickMenu(tester, "File", ["Make classic skin"]);
      await tester.pump();
      expect(find.textContaining("classic skins can’t run"), findsWidgets);
      await tester.tap(find.text("Close"));
      await tester.pump();
      expect(find.text("Close"), findsNothing);
      expect(host.adopted, isEmpty);
    });
  });

  test("every reason has words", () async {
    final l10n = await SkinStudioLocalizations.delegate.load(
      const Locale("en"),
    );
    for (final code in ConversionBlockerCode.values) {
      expect(ConvertPanel.reason(l10n, code), isNotEmpty);
    }
  });
}
