import "dart:io";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/window_view.dart";
import "package:amped_skin_studio/src/panels/console_panel.dart";
import "package:amped_skin_studio/src/panels/preview_panel.dart";
import "package:amped_skin_studio/src/panels/reference_panel.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "code_field.dart";
import "support.dart";

void main() {
  test("a preview tab is replaced until something keeps it", () {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    c.browse("notes.txt");
    c.browse("skin.xml");
    expect(c.openPaths, ["skin.xml"]);
    c.setText("skin.xml", "${c.textOf("skin.xml")}\n");
    expect(c.isPreviewTab("skin.xml"), isFalse);
    c.browse("notes.txt");
    c.pick("skin.xml");
    c.split(Axis.horizontal);
    expect(c.isPreviewTab("notes.txt"), isFalse);
    c.browse("scripts/main.m");
    c.open("scripts/main.m");
    expect(c.isPreviewTab("scripts/main.m"), isFalse);
    c.browse("missing.txt");
    expect(c.openPaths, ["skin.xml", "notes.txt", "scripts/main.m"]);
  });

  test("tabs are moved", () {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    c.open("notes.txt");
    c.open("skin.xml");
    c.open("scripts/main.m");
    c.move("scripts/main.m", "notes.txt");
    expect(c.openPaths, ["scripts/main.m", "notes.txt", "skin.xml"]);
    c.move("scripts/main.m", "skin.xml");
    expect(c.openPaths, ["notes.txt", "skin.xml", "scripts/main.m"]);
    c.move("nothing", "skin.xml");
    expect(c.openPaths.first, "notes.txt");
  });

  test("a file with errors is marked, shown or not", () {
    final c = SkinStudioController(
      sampleProject(script: "System.onScriptLoaded() { nope = 1; }"),
    );
    addTearDown(c.dispose);
    c.open("scripts/main.m");
    c.analyzeNow();
    c.open("notes.txt");
    c.analyzeNow();
    expect(c.hasError("scripts/main.m"), isTrue);
    expect(c.hasError("notes.txt"), isFalse);
    c.close("scripts/main.m");
    expect(c.hasError("scripts/main.m"), isFalse);
    c.setText(
      "skin.xml",
      '<WasabiXML><bitmap id="a" file="no.png"/></WasabiXML>',
    );
    expect(c.hasError("skin.xml"), isTrue);
  });

  test("panels have tabs that are kept in the project file", () {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    c.open("notes.txt");
    c.openPanel(StudioPanel.console);
    expect(c.activePath, "::console");
    final saved = SkinStudioFile.decode(c.snapshot().encode())!;
    final again = SkinStudioController(saved.project, restore: saved);
    addTearDown(again.dispose);
    expect(again.openPaths, ["notes.txt", "::console"]);
    expect(StudioPanel.of(again.activePath), StudioPanel.console);
  });

  testWidgets("the console and the reference open in tabs and split", (
    tester,
  ) async {
    rootBundle.clear();
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c.open("notes.txt");
    await tester.pumpAndSettle();
    await showConsole(tester);
    await tester.tap(find.byTooltip("Open in a tab"));
    await tester.pumpAndSettle();
    expect(c.activePath, "::console");
    expect(find.byType(ConsolePanel), findsNWidgets(2));
    await tester.tap(toolButton("Reference"));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip("Open in a tab").last);
    await tester.pumpAndSettle();
    expect(c.activePath, "::reference");
    expect(find.byType(ReferencePanel), findsOneWidget);
    c.pick("notes.txt");
    c.split(Axis.horizontal);
    await tester.pumpAndSettle();
    expect(codeField, findsWidgets);
    expect(find.byType(ReferencePanel), findsOneWidget);
  });

  testWidgets("a tab is dragged onto another", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c
      ..open("notes.txt")
      ..open("skin.xml");
    await tester.pumpAndSettle();
    final from = tester.getCenter(find.byTooltip("Close skin.xml"));
    final to = tester.getCenter(find.byTooltip("Close notes.txt"));
    final drag = await tester.startGesture(
      from - const Offset(40, 0),
      kind: PointerDeviceKind.mouse,
    );
    await drag.moveTo(to - const Offset(40, 0));
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();
    expect(c.openPaths, ["skin.xml", "notes.txt"]);
  });

  testWidgets("a classic skin's preview opens the bitmap of a part", (
    tester,
  ) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.classic, "C"),
    );
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.tap(find.byTooltip("Preview pane"));
    await tester.pumpAndSettle();
    final view = find.byType(ClassicWindowView);
    expect(view, findsOneWidget);
    final window = find.descendant(
      of: view,
      matching: find.byType(CustomPaint),
    );
    await tester.tapAt(tester.getTopLeft(window.first) + const Offset(40, 180));
    await tester.pumpAndSettle();
    expect(c.activePath, "cbuttons.bmp");
  });

  testWidgets("a modern skin's preview is loaded again after a change", (
    tester,
  ) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    final host = FakeHost();
    await pumpStudio(tester, c, host);
    c.openPanel(StudioPanel.preview);
    await tester.pumpAndSettle();
    expect(host.renders, 1);
    expect(find.text("This skin cannot be drawn here"), findsOneWidget);

    var released = 0;
    host.rendered = () => SkinRender(
      WasabiSkinPreviewController(
        directory: Directory("/no/such/skin"),
        name: "Sample",
        title: "preview",
        settings: () async => (null, const <WasabiGammaSet>[]),
      ),
      onDispose: () async => released++,
    );
    c.setText("notes.txt", "changed");
    await tester.pump(PreviewPanel.delay * 2);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    expect(host.renders, 2);
    expect(find.byType(WasabiSkinPreview), findsOneWidget);
    await tester.tap(find.text("Refresh"));
    await tester.pump();
    await tester.pump();
    expect(host.renders, 3);
    c.close("::preview");
    await tester.pump();
    await tester.pump();
    expect(released, 2);
  });
}
