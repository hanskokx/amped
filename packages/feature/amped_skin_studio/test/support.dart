import "dart:typed_data";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_studio_ui/amped_studio_ui.dart" hide StudioPanel;
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

class FakeHost implements SkinStudioHost {
  @override
  final MemoryKeyValueStore store = MemoryKeyValueStore();

  int saves = 0;
  final List<(Uint8List, String)> exports = [];

  int opens = 0;
  final List<SkinKind> creates = [];

  int previews = 0;
  int stops = 0;

  @override
  Future<void> preview(
    SkinProject project, {
    void Function(String folder)? onFolder,
  }) async {
    previews++;
    onFolder?.call(folder);
  }

  String folder = "/preview";

  final List<SkinProject> runs = [];
  int runStops = 0;

  @override
  Future<void> runScripts(
    SkinProject project, {
    void Function(String folder)? onFolder,
  }) async {
    runs.add(project);
    onFolder?.call(folder);
  }

  @override
  Future<void> stopScripts() async => runStops++;

  int renders = 0;
  SkinRender? Function()? rendered;

  @override
  Future<SkinRender?> render(SkinProject project) async {
    renders++;
    return rendered?.call();
  }

  @override
  Future<void> stopPreview() async => stops++;

  /// The name [open], [openFolder] and [openPath] answer with: a failure.
  String? failure;

  @override
  Future<String?> open() async {
    opens++;
    return failure;
  }

  int folderOpens = 0;

  @override
  Future<String?> openFolder() async {
    folderOpens++;
    return failure;
  }

  final List<String> opened = [];
  final Set<String> gone = {};
  int closes = 0;

  @override
  Future<String?> openPath(String path) async {
    opened.add(path);
    return failure;
  }

  @override
  Future<bool> isThere(String path) async => !gone.contains(path);

  @override
  Future<void> close() async => closes++;

  @override
  void create(SkinKind kind) => creates.add(kind);

  final List<SkinProject> adopted = [];

  List<Uint8List> images = [];
  (String, Uint8List)? cursor;

  @override
  Future<(String, Uint8List)?> pickCursor() async => cursor;

  @override
  Future<List<Uint8List>> pickImages() async => images;

  @override
  Future<void> adopt(SkinProject project) async => adopted.add(project);

  @override
  Future<bool> save(SkinStudioFile file) async {
    saves++;
    saved = file;
    return saves > 0 && !cancelSave;
  }

  SkinStudioFile? saved;
  bool cancelSave = false;

  @override
  Future<void> export(Uint8List bytes, String fileName) async =>
      exports.add((bytes, fileName));
}

const goodScript = """
#include <lib/std.mi>
Global Button Play;
System.onScriptLoaded() {
  Play = getScriptGroup().getObject("play");
}
""";

SkinProject sampleProject({String script = goodScript}) =>
    SkinProject.blank(SkinKind.modern, "Sample")
      ..files.writeText("scripts/main.m", script)
      ..files.writeText("notes.txt", "hello");

Future<void> pumpStudio(
  WidgetTester tester,
  SkinStudioController controller,
  SkinStudioHost host,
) async {
  tester.view.physicalSize = const Size(1400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SkinStudioFlow(controller: controller, host: host),
      ),
    ),
  );
}

/// The button of the dock's or a tool rail called [label].
Finder toolButton(String label) =>
    find.byWidgetPredicate((w) => w is ToolButton && w.label == label);

/// Zooms the drawing editor out to 4×: a cursor opens as large as it fits.
Future<void> zoomTo4(WidgetTester tester) async {
  await tester.pumpAndSettle();
  while (find.text("4×").evaluate().isEmpty) {
    await tester.tap(find.byTooltip("Zoom out").first);
    await tester.pump();
  }
}

/// The tab of that name in a tab bar.
Finder tabLabel(String label) => find.descendant(
  of: find.byType(StudioTabs),
  matching: find.text(label),
);

/// Picks [label] in the drawing editor's View menu: the grid, the outlines
/// or a panel.
Future<void> pickView(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip("View"));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

/// Shows the console in the panel under the editor.
Future<void> showConsole(WidgetTester tester) async {
  await tester.tap(tabLabel("Console"));
  await tester.pumpAndSettle();
}
