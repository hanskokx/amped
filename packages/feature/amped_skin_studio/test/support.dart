import "dart:typed_data";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

class FakeHost implements SkinStudioHost {
  @override
  // Past the first opening of the reference: the pointer at it bobs for good,
  // which would keep a test from ever settling.
  final MemoryKeyValueStore store = MemoryKeyValueStore()
    ..setString("amped.skin_studio.layout", '{"on":["reference seen"]}');

  @override
  bool hasSystemMenus = false;

  @override
  bool isFront = true;

  /// What was last shown in the system's menu bar.
  List<MenuStripMenu>? menus;

  @override
  void showMenus(List<MenuStripMenu>? shown) => menus = shown;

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
  List<(String, Uint8List)> fonts = [];
  (String, Uint8List)? cursor;

  @override
  Future<(String, Uint8List)?> pickCursor() async => cursor;

  @override
  Future<List<Uint8List>> pickImages() async => images;

  @override
  Future<List<(String, Uint8List)>> pickFonts() async => fonts;

  (String, Uint8List)? picture;

  @override
  Future<(String, Uint8List)?> pickPicture() async => picture;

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
  Future<bool> export(Uint8List bytes, String fileName) async {
    if (cancelExport) return false;
    exports.add((bytes, fileName));
    onExport?.call();
    await exporting;
    return true;
  }

  /// What happens while the export's dialog is open.
  VoidCallback? onExport;

  /// What the export waits for before it answers.
  Future<void>? exporting;

  bool cancelExport = false;
  final List<SkinStudioFile> keeps = [];

  @override
  Future<void> keep(SkinStudioFile file) async => keeps.add(file);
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

/// The name of a menu of the menu bar.
Finder menuName(String name) => find.descendant(
  of: find.byType(PlatformMenuStrip),
  matching: find.text(name),
);

/// A line of an open menu; a panel may be titled like it.
Finder menuLine(String label) => find
    .descendant(
      of: find.byWidgetPredicate(
        (w) => w is MenuItemButton || w is SubmenuButton,
      ),
      matching: find.text(label),
    )
    .last;

/// Picks the line at [path] in the [menu] of the menu bar.
Future<void> pickMenu(
  WidgetTester tester,
  String menu,
  List<String> path,
) async {
  await tester.tap(menuName(menu));
  await tester.pumpAndSettle();
  for (final label in path) {
    await tester.tap(menuLine(label));
    await tester.pumpAndSettle();
  }
}

/// Opens the command palette from the View menu.
Future<void> openPalette(WidgetTester tester) =>
    pickMenu(tester, "View", ["Command palette..."]);

/// Picks [label] in the View menu or, for a panel, the Window menu.
Future<void> pickView(WidgetTester tester, String label) async {
  const panels = {"Color", "Properties", "Layers", "Preview"};
  await pickMenu(tester, panels.contains(label) ? "Window" : "View", [label]);
}

/// Shows the console in the panel under the editor.
Future<void> showConsole(WidgetTester tester) async {
  await tester.tap(tabLabel("Console"));
  await tester.pumpAndSettle();
}
