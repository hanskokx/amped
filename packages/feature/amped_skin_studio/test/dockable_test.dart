import "dart:convert";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/color_picker.dart";
import "package:amped_skin_studio/src/graphics/layer_panel.dart";
import "package:amped_skin_studio/src/graphics/studio_layout.dart";
import "package:amped_storage/amped_storage.dart";
import "package:dockable_toolbar/dockable_toolbar.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

void main() {
  test("placements and closed panels are kept", () {
    final store = MemoryKeyValueStore();
    const left = DockableToolbarPlacement(
      offset: Offset(4, 8),
      orientation: DockableToolbarOrientation.vertical,
      dockEdge: DockableToolbarDockEdge.left,
    );
    StudioLayout(store)
      ..place("layers", left)
      ..setOpen("color", open: false);
    final again = StudioLayout(store);
    expect(
      again.placementOf(
        "layers",
        const DockableToolbarPlacement(
          offset: Offset.zero,
          orientation: DockableToolbarOrientation.horizontal,
        ),
      ),
      left,
    );
    expect(again.isOpen("color"), isFalse);
    expect(again.isOpen("layers"), isTrue);
  });

  test("settings that are not a layout are passed over", () {
    final store = MemoryKeyValueStore({StudioLayout.storeKey: "{"});
    expect(StudioLayout(store).isOpen("color"), isTrue);
  });

  testWidgets("a panel is closed, stays closed and is opened again", (
    tester,
  ) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.classic, "Sample"),
    )..open("volume.bmp");
    addTearDown(c.dispose);
    final host = FakeHost();
    await pumpStudio(tester, c, host);
    await tester.pumpAndSettle();
    expect(find.byType(ColorPicker), findsOneWidget);
    expect(find.byType(LayerPanel), findsOneWidget);
    await tester.tap(find.byTooltip("Color"));
    await tester.pumpAndSettle();
    expect(find.byType(ColorPicker), findsNothing);
    final kept = jsonDecode(host.store.getString(StudioLayout.storeKey)!);
    expect((kept as Map)["closed"], ["color"]);
    // A panel dragged off its edge is remembered where it was left.
    await tester.drag(
      find.byKey(const ValueKey("dockable_toolbar_handle_layers")),
      const Offset(-200, 40),
    );
    await tester.pumpAndSettle();
    final places =
        (jsonDecode(host.store.getString(StudioLayout.storeKey)!)
                as Map)["places"]
            as Map;
    expect((places["layers"] as Map)["dockEdge"], isNull);
    // The swatch under the tools brings the colors back.
    await tester.tap(find.bySemanticsLabel(RegExp("Foreground color")).first);
    await tester.pumpAndSettle();
    expect(find.byType(ColorPicker), findsOneWidget);
  });
}
