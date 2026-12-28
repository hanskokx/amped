import "dart:typed_data";

import "package:amped_shared_ui/design.dart" show StudioSlider;
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

const _red = 0xFFFF0000;
const _black = 0xFF000000;

BitmapDocument _black2() => BitmapDocument.filled(2, 2, _black);

Uint8List _file() => BitmapDocument.filled(2, 2, _black, isPng: true).encode();

void main() {
  test("layers are drawn over each other, and undone as steps", () {
    final doc = _black2();
    expect(doc.layered, isFalse);
    doc
      ..addLayer("Top")
      ..beginStep()
      ..setPixel(0, 0, _red);
    expect((doc.pixel(0, 0), doc.pixel(1, 1)), (_red, _black));
    doc.setOpacity(0.5);
    expect(doc.pixel(0, 0), 0xFF800000);
    doc.showLayer(1, visible: false);
    expect(doc.pixel(0, 0), _black);
    doc
      ..undo()
      ..undo();
    expect(doc.pixel(0, 0), _red);
    doc.redo();
    expect(doc.pixel(0, 0), 0xFF800000);
    // With the bottom hidden a bitmap without alpha shows black.
    doc.showLayer(0, visible: false);
    expect(doc.pixel(1, 1), _black);
    doc
      ..moveLayer(-1)
      ..moveLayer(-1);
    expect(doc.layers.first.name, "Top");
    doc
      ..removeLayer()
      ..removeLayer();
    expect(doc.layers, hasLength(1));
  });

  test("layers go to a project file and come back", () {
    final doc = _black2()
      ..addLayer("Top")
      ..beginStep()
      ..setPixel(1, 0, _red);
    final other = _black2();
    expect(other.loadLayers(doc.saveLayers()), isTrue);
    expect(other.layers.map((l) => l.name), ["", "Top"]);
    expect(other.pixel(1, 0), _red);
    expect(
      BitmapDocument.filled(3, 3, _black).loadLayers(doc.saveLayers()),
      isFalse,
    );
    expect(other.loadLayers(const []), isFalse);
  });

  test("a project is saved with its layers and opened again", () {
    final project = sampleProject()..files.write("art/a.png", _file());
    final c = SkinStudioController(project)..open("art/a.png");
    addTearDown(c.dispose);
    final doc = c.bitmapFor("art/a.png")!..addLayer("Top");
    c.commit("art/a.png");
    // An empty layer changes no pixel, and still has to be saved.
    expect(c.hasUnsavedChanges, isTrue);
    c.markSaved();
    doc
      ..beginStep()
      ..setPixel(0, 0, _red);
    c.commit("art/a.png");
    c.debug.toggleBreakpoint("scripts/main.m", 2);

    final read = SkinStudioFile.decode(c.snapshot().encode())!;
    final again = SkinStudioController(read.project, restore: read);
    addTearDown(again.dispose);
    expect(again.activePath, "art/a.png");
    expect(again.debug.breakpoints, hasLength(1));
    expect(again.bitmapFor("art/a.png")!.layers, hasLength(2));
    expect(again.hasUnsavedChanges, isFalse);
    // A file brought in over the picture has no layers.
    again.addFile("art/a.png", _file());
    expect(again.snapshot().layers, isEmpty);
  });

  testWidgets("a save that is cancelled leaves the project unsaved", (
    tester,
  ) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    final host = FakeHost()..cancelSave = true;
    await pumpStudio(tester, c, host);
    c
      ..open("notes.txt")
      ..setText("notes.txt", "changed");
    await tester.pumpAndSettle();
    await pickMenu(tester, "File", ["Save"]);
    await tester.pump(const Duration(seconds: 1));
    expect(c.hasUnsavedChanges, isTrue);
    host.cancelSave = false;
    await pickMenu(tester, "File", ["Save"]);
    await tester.pump(const Duration(seconds: 1));
    expect(c.hasUnsavedChanges, isFalse);
  });

  testWidgets("adds, hides, orders and removes layers", (tester) async {
    final project = sampleProject()..files.write("art/a.png", _file());
    final c = SkinStudioController(project)..open("art/a.png");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    Future<void> press(Finder what) async {
      await tester.tap(what);
      await tester.pump();
    }

    // The layers have the column to themselves.
    await pickView(tester, "Color");
    await pickView(tester, "Preview");
    await press(find.byTooltip("Add layer"));
    final doc = c.bitmapFor("art/a.png")!;
    expect(doc.layers, hasLength(2));
    await pickMenu(tester, "Layer", ["Move layer down"]);
    expect(doc.layers.first.name, "Layer 2");
    await pickMenu(tester, "Layer", ["Move layer up"]);
    await press(find.byTooltip("Hide layer").first);
    expect(doc.layers.last.visible, isFalse);
    await press(find.text("Background"));
    expect(doc.active, 0);
    await tester.drag(find.byType(StudioSlider), const Offset(-200, 0));
    await tester.pump();
    expect(doc.layers.first.opacity, lessThan(1));
    await press(find.byTooltip("Remove layer"));
    expect(doc.layers, hasLength(1));
  });
}
