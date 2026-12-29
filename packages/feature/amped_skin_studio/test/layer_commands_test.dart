import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/commands/command_state.dart";
import "package:amped_skin_studio/src/commands/layer_commands.dart";
import "package:amped_skin_studio/src/commands/studio_command_id.dart";
import "package:amped_skin_studio/src/generated/skin_studio_localizations_en.dart";
import "package:amped_skin_studio/src/graphics/layer_panel.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

final l10n = SkinStudioLocalizationsEn();

void main() {
  late BitmapDocument document;
  var renames = 0;

  setUp(() {
    renames = 0;
    document = BitmapDocument.filled(4, 4, 0xFFFFFFFF)
      ..addLayer("two")
      ..addLayer("three");
  });

  CommandStates states() => layerCommands(
    document,
    l10n,
    onChange: (change) => change(),
    onRename: () => renames++,
    onStyle: () {},
  );

  test("merge down is dimmed on the bottom layer", () {
    document.active = 0;
    expect(states()[StudioCommandId.mergeDown]!.run, isNull);
    document.active = 1;
    expect(states()[StudioCommandId.mergeDown]!.run, isNotNull);
  });

  test("the blend in use is ticked", () {
    expect(states()[StudioCommandId.blendNormal]!.checked, isTrue);
    states()[StudioCommandId.blendMultiply]!.run!();
    expect(states()[StudioCommandId.blendMultiply]!.checked, isTrue);
  });

  test("show and lock are ticked", () {
    expect(states()[StudioCommandId.showLayer]!.checked, isTrue);
    expect(states()[StudioCommandId.lockLayer]!.checked, isFalse);
    states()[StudioCommandId.lockLayer]!.run!();
    expect(states()[StudioCommandId.lockLayer]!.checked, isTrue);
    for (final id in [
      StudioCommandId.renameLayer,
      StudioCommandId.removeLayer,
      StudioCommandId.blendMultiply,
      StudioCommandId.addMask,
    ]) {
      expect(states()[id]!.run, isNull, reason: id.name);
    }
  });

  test("group groups the layers picked", () {
    document.picks.picked.addAll([
      document.layers[0].pixels,
      document.layers[2].pixels,
    ]);
    states()[StudioCommandId.group]!.run!();
    final grouped = [
      for (final layer in document.layers)
        if (layer.group != null) layer.name,
    ];
    expect(grouped, hasLength(2));
    expect(grouped, contains("three"));
  });

  test("picking the ticked Edit mask goes back to the picture", () {
    states()[StudioCommandId.addMask]!.run!();
    document.editingMask = true;
    states()[StudioCommandId.editMask]!.run!();
    expect(document.editingMask, isFalse);
    states()[StudioCommandId.editMask]!.run!();
    expect(document.editingMask, isTrue);
  });

  test("acts on the layer that is active when it is run", () {
    final built = states();
    document.active = 0;
    built[StudioCommandId.lockLayer]!.run!();
    expect([for (final l in document.layers) l.locked], [true, false, false]);
    built[StudioCommandId.showLayer]!.run!();
    expect(document.layers[0].visible, isFalse);
    document.active = 1;
    built[StudioCommandId.renameLayer]!.run!();
    expect(document.picks.renaming, same(document.layers[1].pixels));
  });

  testWidgets("renaming unfolds the group and is dropped with the list", (
    tester,
  ) async {
    document
      ..active = 0
      ..group("g");
    var shown = true;
    late StateSetter rebuild;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: SkinStudioLocalizations.localizationsDelegates,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return shown
                  ? LayerPanel(document: document, onChange: (run) => run())
                  : const SizedBox();
            },
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip("Collapse group"));
    await tester.pumpAndSettle();
    states()[StudioCommandId.renameLayer]!.run!();
    await tester.pumpAndSettle();
    // Beside the opacity's own field.
    expect(find.byType(EditableText), findsNWidgets(2));
    rebuild(() => shown = false);
    await tester.pumpAndSettle();
    expect(document.picks.renaming, isNull);
  });

  test("renaming asks for the name field", () {
    states()[StudioCommandId.renameLayer]!.run!();
    expect(renames, 1);
    expect(document.picks.renaming, same(document.layers[2].pixels));
  });

  testWidgets("renaming from outside opens the name field", (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [SkinStudioLocalizations.delegate],
        home: StudioTheme(
          child: Scaffold(
            body: LayerPanel(document: document, onChange: (c) => c()),
          ),
        ),
      ),
    );
    expect(find.byType(PlatformTextField), findsOneWidget, reason: "opacity");
    document.picks.renaming = document.layers[1].pixels;
    await tester.pump();
    expect(find.byType(EditableText), findsNWidgets(2));
  });

  void run(StudioCommandId id) => states()[id]!.run!();

  test("a vector mask is added, turned off, unlinked and removed", () {
    run(StudioCommandId.revealAllVectorMask);
    expect(states()[StudioCommandId.enableVectorMask]!.checked, isTrue);
    run(StudioCommandId.enableVectorMask);
    expect(states()[StudioCommandId.enableVectorMask]!.checked, isFalse);
    run(StudioCommandId.linkVectorMask);
    expect(states()[StudioCommandId.linkVectorMask]!.checked, isFalse);
    final editing = document.editingVector;
    run(StudioCommandId.editVectorMask);
    expect(document.editingVector, !editing);
    run(StudioCommandId.editVectorMask);
    expect(document.editingVector, editing);
    run(StudioCommandId.rasterizeVectorMask);
    expect(document.vectorOf(null), isNull);
    run(StudioCommandId.hideAllVectorMask);
    run(StudioCommandId.removeVectorMask);
    expect(document.vectorOf(null), isNull);
  });

  test("a layer mask is inverted, applied and removed", () {
    run(StudioCommandId.hideAllMask);
    run(StudioCommandId.enableMask);
    run(StudioCommandId.linkMask);
    expect(states()[StudioCommandId.enableMask]!.checked, isFalse);
    expect(states()[StudioCommandId.linkMask]!.checked, isFalse);
    document.editingMask = true;
    run(StudioCommandId.invertMask);
    run(StudioCommandId.applyMask);
    expect(document.maskOf(null), isNull);
    run(StudioCommandId.maskFromTransparency);
    run(StudioCommandId.removeMask);
    expect(document.maskOf(null), isNull);
  });

  test("layers picked together are duplicated, blended and removed", () {
    void pick() {
      document.active = 2;
      document.picks.picked
        ..clear()
        ..addAll([document.layers[1].pixels, document.layers[2].pixels]);
    }

    pick();
    run(StudioCommandId.blendScreen);
    expect(
      document.layers.where((l) => l.blend == LayerBlend.screen),
      hasLength(2),
    );
    run(StudioCommandId.showLayer);
    expect(document.layers.where((l) => !l.visible), hasLength(2));
    run(StudioCommandId.duplicateLayer);
    expect(document.layers, hasLength(5));
    pick();
    run(StudioCommandId.removeLayer);
    expect(document.layers, hasLength(3));
  });

  test("layers are added, moved, ungrouped and flattened", () {
    run(StudioCommandId.addLayer);
    run(StudioCommandId.layerDown);
    run(StudioCommandId.layerUp);
    run(StudioCommandId.duplicateLayer);
    run(StudioCommandId.removeLayer);
    expect(document.layers, hasLength(4));
    run(StudioCommandId.renameLayer);
    expect(renames, 1);
    run(StudioCommandId.group);
    run(StudioCommandId.ungroup);
    expect(document.layers.every((l) => l.group == null), isTrue);
    run(StudioCommandId.clippingMask);
    expect(document.layers[document.active].clipped, isTrue);
    run(StudioCommandId.mergeDown);
    expect(document.layers, hasLength(3));
    run(StudioCommandId.flatten);
    expect(document.layers, hasLength(1));
  });
}
