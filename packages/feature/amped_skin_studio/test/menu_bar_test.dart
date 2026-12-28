import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

Future<(SkinStudioController, FakeHost)> _open(
  WidgetTester tester, {
  String path = "scripts/main.m",
  FakeHost? host,
}) async {
  final c = SkinStudioController(sampleProject(), unsaved: true);
  addTearDown(c.dispose);
  final shown = host ?? FakeHost();
  await pumpStudio(tester, c, shown);
  c
    ..createFile("art.png", size: (16, 16))
    ..open(path);
  await tester.pumpAndSettle();
  return (c, shown);
}

MenuStripItem _item(List<MenuStripMenu> menus, String id) {
  Iterable<MenuStripEntry> flatten(List<MenuStripEntry> entries) sync* {
    for (final entry in entries) {
      yield entry;
      if (entry is MenuStripSubmenu) yield* flatten(entry.entries);
    }
  }

  return [
    for (final menu in menus) ...flatten(menu.entries),
  ].whereType<MenuStripItem>().firstWhere((i) => i.id == id);
}

List<MenuStripMenu> _shown(WidgetTester tester) =>
    tester.widget<PlatformMenuStrip>(find.byType(PlatformMenuStrip)).menus;

void main() {
  testWidgets("File > Save saves", (tester) async {
    final (_, host) = await _open(tester);
    await pickMenu(tester, "File", ["Save"]);
    expect(host.saves, 1);
  });

  testWidgets("File > New > Classic skin starts one", (tester) async {
    final (_, host) = await _open(tester);
    await pickMenu(tester, "File", ["New", "Classic skin"]);
    expect(host.creates, [SkinKind.classic]);
  });

  testWidgets("the menus follow the pane worked in", (tester) async {
    final (c, _) = await _open(tester, path: "art.png");
    expect(_item(_shown(tester), "canvasSize").onSelected, isNotNull);
    c
      ..open("scripts/main.m")
      ..pick("art.png")
      ..split(Axis.horizontal);
    await tester.pumpAndSettle();
    c.activate("scripts/main.m");
    await tester.pumpAndSettle();
    expect(_item(_shown(tester), "compile").onSelected, isNotNull);
    expect(
      () => _item(_shown(tester), "canvasSize"),
      throwsA(isA<StateError>()),
    );
  });

  testWidgets("search and compile are dimmed where they cannot work", (
    tester,
  ) async {
    final (c, _) = await _open(tester, path: "art.png");
    expect(_item(_shown(tester), "findInFiles").onSelected, isNull);
    c.open("skin.xml");
    await tester.pumpAndSettle();
    expect(_item(_shown(tester), "findInFiles").onSelected, isNotNull);
    expect(_item(_shown(tester), "compile").onSelected, isNull);
    c.open("scripts/main.m");
    await tester.pumpAndSettle();
    expect(_item(_shown(tester), "compile").onSelected, isNotNull);
  });

  testWidgets("Group follows the layers picked with Shift", (tester) async {
    await _open(tester, path: "art.png");
    await pickMenu(tester, "Layer", ["New layer"]);
    await pickMenu(tester, "Layer", ["Group"]);
    expect(_item(_shown(tester), "group").onSelected, isNull);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.ensureVisible(find.text("Background"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Background"));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(_item(_shown(tester), "group").onSelected, isNotNull);
  });

  testWidgets("ticks follow the state", (tester) async {
    await _open(tester, path: "art.png");
    final rulers = _item(_shown(tester), "rulers").checked!;
    await pickMenu(tester, "View", ["Rulers"]);
    expect(_item(_shown(tester), "rulers").checked, !rulers);
    final layers = _item(_shown(tester), "layersPanel").checked!;
    await pickMenu(tester, "Window", ["Layers"]);
    expect(_item(_shown(tester), "layersPanel").checked, !layers);
  });

  testWidgets("Layer > Rename layer asks for the name", (tester) async {
    await _open(tester, path: "art.png");
    await pickView(tester, "Layers");
    await pickView(tester, "Layers");
    final fields = tester.widgetList(find.byType(EditableText)).length;
    await pickMenu(tester, "Layer", ["Rename layer..."]);
    expect(find.byType(EditableText), findsNWidgets(fields + 1));
  });

  testWidgets("the start page has the bar", (tester) async {
    final host = FakeHost();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SkinStudioFlow(controller: null, host: host),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_item(_shown(tester), "save").onSelected, isNull);
    expect(_item(_shown(tester), "open").onSelected, isNotNull);
    await pickMenu(tester, "File", ["Open..."]);
    expect(host.opens, 1);
  });

  testWidgets("a dialog leaves only the text commands", (tester) async {
    final host = FakeHost()..hasSystemMenus = true;
    await _open(tester, path: "art.png", host: host);
    expect(find.byType(PlatformMenuStrip), findsNothing);
    final context = tester.element(find.byType(SkinStudioFlow));
    unawaitedDialog(context);
    await tester.pumpAndSettle();
    expect(_item(host.menus!, "save").onSelected, isNull);
    expect(_item(host.menus!, "canvasSize").onSelected, isNull);
  });

  testWidgets("a system menu bar gets the menus", (tester) async {
    final host = FakeHost()..hasSystemMenus = true;
    await _open(tester, host: host);
    expect(host.menus, hasLength(8));
    await tester.pumpWidget(const SizedBox());
    expect(host.menus, isNull);
  });
}

void unawaitedDialog(BuildContext context) {
  showDialog<void>(context: context, builder: (_) => const Dialog()).ignore();
}
