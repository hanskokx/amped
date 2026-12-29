import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/commands/command_state.dart";
import "package:amped_skin_studio/src/commands/studio_command_id.dart";
import "package:amped_skin_studio/src/graphics/bitmap_editor.dart";
import "package:amped_skin_studio/src/graphics/cursor_editor.dart";
import "package:amped_skin_studio/src/graphics/paint_state.dart";
import "package:amped_skin_studio/src/graphics/studio_layout.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

void main() {
  late BitmapDocument document;
  late PaintState paint;
  late StudioLayout layout;

  setUp(() {
    document = BitmapDocument.filled(8, 8, 0xFFFFFFFF);
    paint = PaintState();
    layout = StudioLayout(MemoryKeyValueStore());
  });

  Widget editor(EditorCommands? commands, {Key? key}) => BitmapEditor(
    key: key,
    path: "a.png",
    document: document,
    onChanged: () {},
    clipboard: null,
    onCopy: (_) {},
    paint: paint,
    layout: layout,
    commands: commands,
  );

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [SkinStudioLocalizations.delegate],
        home: StudioTheme(child: Scaffold(body: child)),
      ),
    );
    await tester.pump();
  }

  CommandState? state(EditorCommands commands, StudioCommandId id) =>
      commands.states[id];

  Future<void> run(
    WidgetTester tester,
    EditorCommands commands,
    StudioCommandId id,
  ) async {
    state(commands, id)!.run!();
    await tester.pump();
    await tester.pump();
  }

  testWidgets("copy takes the layer with nothing selected, and cut needs "
      "another to be left", (tester) async {
    final commands = EditorCommands();
    await pump(tester, editor(commands));
    expect(state(commands, StudioCommandId.copy)!.run, isNotNull);
    expect(state(commands, StudioCommandId.cut)!.run, isNull);
    await run(tester, commands, StudioCommandId.selectAll);
    expect(state(commands, StudioCommandId.cut)!.run, isNotNull);
  });

  testWidgets("undo follows the document", (tester) async {
    final commands = EditorCommands();
    await pump(tester, editor(commands));
    expect(state(commands, StudioCommandId.undo)!.run, isNull);
    await run(tester, commands, StudioCommandId.selectAll);
    await run(tester, commands, StudioCommandId.delete);
    expect(state(commands, StudioCommandId.undo)!.run, isNotNull);
    await run(tester, commands, StudioCommandId.undo);
    expect(state(commands, StudioCommandId.redo)!.run, isNotNull);
  });

  testWidgets("grid is ticked once turned on", (tester) async {
    final commands = EditorCommands();
    await pump(tester, editor(commands));
    expect(state(commands, StudioCommandId.grid)!.checked, isFalse);
    await run(tester, commands, StudioCommandId.grid);
    expect(state(commands, StudioCommandId.grid)!.checked, isTrue);
  });

  testWidgets("zoom in stops at 16", (tester) async {
    final commands = EditorCommands();
    await pump(tester, editor(commands));
    for (var i = 0; i < 4; i++) {
      state(commands, StudioCommandId.zoomIn)!.run?.call();
      await tester.pump();
      await tester.pump();
    }
    expect(state(commands, StudioCommandId.zoomIn)!.run, isNull);
    expect(state(commands, StudioCommandId.zoomOut)!.run, isNotNull);
  });

  testWidgets("a pane that is no longer active withdraws", (tester) async {
    final commands = EditorCommands();
    await pump(tester, editor(commands, key: const ValueKey("one")));
    expect(commands.states, isNotEmpty);
    await pump(tester, editor(null, key: const ValueKey("one")));
    expect(commands.states, isEmpty);
    await pump(tester, editor(commands, key: const ValueKey("one")));
    await pump(tester, editor(commands, key: const ValueKey("two")));
    expect(commands.states, isNotEmpty);
  });

  test("publishing the same states again tells nobody", () {
    final commands = EditorCommands();
    var told = 0;
    commands.addListener(() => told++);
    final owner = Object();
    commands.publish(owner, {StudioCommandId.undo: CommandState(() {})});
    commands.publish(owner, {StudioCommandId.undo: CommandState(() {})});
    expect(told, 1);
    commands.publish(owner, {StudioCommandId.undo: const CommandState(null)});
    expect(told, 2);
  });

  testWidgets("a cursor has no canvas size, but can import", (tester) async {
    // Wired through the cursor editor.
    final controller = SkinStudioController(sampleProject());
    addTearDown(controller.dispose);
    final commands = EditorCommands();
    controller.createCursor("Cursors/test.cur");
    await pump(
      tester,
      CursorEditor(
        path: "Cursors/test.cur",
        document: controller.cursorFor("Cursors/test.cur")!,
        onChanged: () {},
        clipboard: null,
        onCopy: (_) {},
        onAnimate: () {},
        paint: paint,
        pickImages: () async => const [],
        layout: layout,
        commands: commands,
      ),
    );
    expect(commands.states, isNot(contains(StudioCommandId.canvasSize)));
    expect(commands.states, contains(StudioCommandId.importImages));
    expect(commands.states, contains(StudioCommandId.makeAnimated));
    expect(commands.states, isNot(contains(StudioCommandId.importStrip)));
  });
}
