import "dart:io";

import "package:amped_code_editor/amped_code_editor.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

const _script = """
#include <lib/std.mi>
Global int count;
twice(int a) {
  int b = a * 2;
  return b;
}
System.onScriptLoaded() {
  count = 1;
  count = twice(count);
}
""";

const _xml = """
<WinampAbstractionLayer>
  <skininfo><name>t</name></skininfo>
  <container id="main">
    <layout id="normal" w="10" h="10"/>
  </container>
  <scripts><script id="s" file="scripts/main.maki"/></scripts>
</WinampAbstractionLayer>
""";

void main() {
  late Directory folder;
  late SkinStudioController controller;
  late WasabiSkinData skin;

  /// The project written out and compiled, as a preview does it.
  Future<void> prepare(WidgetTester tester) async {
    final project = SkinProject.blank(SkinKind.modern, "t")
      ..files.writeText("skin.xml", _xml.replaceAll("Winamp", "Wasabi"))
      ..files.writeText("scripts/main.m", _script);
    controller = SkinStudioController(project);
    addTearDown(controller.dispose);
    expect(controller.compileAll(), 0);
    await tester.runAsync(() async {
      folder = await Directory.systemTemp.createTemp("debug-test");
      for (final path in project.files.paths) {
        final file = File("${folder.path}/$path");
        await file.parent.create(recursive: true);
        await file.writeAsBytes(project.files.read(path)!);
      }
      skin = await WasabiSkinData.load(folder, name: "t");
    });
    addTearDown(() => folder.deleteSync(recursive: true));
  }

  WasabiScriptRuntime start() {
    final runtime = WasabiScriptRuntime(
      skin: skin,
      host: WasabiPreviewHost(title: "t"),
      log: (_) {},
    )..start();
    addTearDown(runtime.dispose);
    return runtime;
  }

  testWidgets("stops at a breakpoint and steps, shown in the panel", (
    tester,
  ) async {
    await prepare(tester);
    final debug = controller.debug
      ..toggleBreakpoint("scripts/main.m", 9)
      ..addWatch("count")
      ..addWatch(" ")
      ..attach()
      ..debugIn(folder.path);
    addTearDown(debug.detach);
    await pumpStudio(tester, controller, FakeHost());
    start();
    await tester.pumpAndSettle();
    expect(debug.isPaused, isTrue);
    expect(find.text("Stopped at scripts/main.m, line 9"), findsOneWidget);
    expect(find.text("count = 1"), findsWidgets);
    expect(controller.activePath, "scripts/main.m");

    await tester.tap(find.byTooltip("Step into"));
    await tester.pumpAndSettle();
    expect(debug.stop!.position!.line, lessThan(7));
    expect(debug.callStack, hasLength(2));
    debug.frame = 1;
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip("Step over"));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip("Step out"));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip("Continue"));
    await tester.pumpAndSettle();
    expect(debug.isPaused, isFalse);
    expect(find.text("Scripts are running."), findsOneWidget);
    debug
      ..removeWatch("count")
      ..pause()
      ..toggleBreakpoint("scripts/main.m", 9)
      ..detach();
    await tester.pumpAndSettle();
    expect(debug.attached, isFalse);
  });

  testWidgets("leaves other skins alone", (tester) async {
    await prepare(tester);
    final debug = controller.debug
      ..toggleBreakpoint("scripts/main.m", 9)
      ..attach()
      ..debugIn("/somewhere/else");
    addTearDown(debug.detach);
    start();
    await tester.pump();
    expect(debug.attached, isFalse);
    expect(debug.isPaused, isFalse);
  });

  testWidgets("a line number sets and clears a breakpoint", (tester) async {
    final c = SkinStudioController(sampleProject())..open("scripts/main.m");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    await tester.tap(toolButton("Debugger"));
    await tester.pump();
    expect(find.text("Preview the skin to debug its scripts."), findsOneWidget);
    await tester.tapAt(
      tester.getTopLeft(find.byType(CodeGutter)) + const Offset(20, 14),
    );
    await tester.pump();
    expect(c.debug.breakpoints, isNotEmpty);
    await tester.tap(find.byTooltip("Remove"));
    await tester.pump();
    expect(c.debug.breakpoints, isEmpty);
    await tester.enterText(
      find.widgetWithText(TextField, "Variable to watch"),
      "Play",
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text("Play = not available"), findsOneWidget);
  });

  testWidgets("previewing attaches the debugger, stopping lets go", (
    tester,
  ) async {
    final host = FakeHost();
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, host);
    await tester.tap(find.text("Preview"));
    await tester.pump();
    expect(WasabiScriptRuntime.observer, c.debug);
    await tester.tap(find.text("Stop preview"));
    await tester.pump();
    expect(WasabiScriptRuntime.observer, isNull);
  });
}
