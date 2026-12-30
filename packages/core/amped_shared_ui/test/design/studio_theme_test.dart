import "package:amped_shared_ui/design.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_theme/amped_theme.dart";
import "package:dockable_toolbar/dockable_toolbar.dart";
import "package:flutter/gestures.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

Widget _themed(Widget child) => MaterialApp(
  home: StudioTheme(child: Material(child: child)),
);

void main() {
  testWidgets("gives Material and toolbars the studio's design", (
    tester,
  ) async {
    late ThemeData theme;
    late DockableToolbarThemeData toolbars;
    await tester.pumpWidget(
      _themed(
        Builder(
          builder: (context) {
            theme = Theme.of(context);
            toolbars = DockableToolbarTheme.of(context);
            return Column(
              children: [
                IconButton(
                  isSelected: true,
                  onPressed: () {},
                  icon: const Icon(Icons.add),
                ),
                TextButton(onPressed: () {}, child: const Text("Keep")),
                const TextButton(onPressed: null, child: Text("Off")),
                Checkbox(value: true, onChanged: (_) {}),
                const TextField(),
              ],
            );
          },
        ),
      ),
    );
    expect(theme.colorScheme.surface, AmpedColors.background);
    expect(toolbars.docked?.border, isNull);
    expect(toolbars.docked?.hideGripUntilHover, isTrue);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: tester.getCenter(find.text("Keep")));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets("draws dockable panels' tabs and buttons as the studio's", (
    tester,
  ) async {
    var closed = 0;
    DockablePanelEntry panel(String id, {String? tabOf}) => DockablePanelEntry(
      id: id,
      title: id,
      closeLabel: "Close $id",
      collapseLabel: "Collapse $id",
      expandLabel: "Expand $id",
      onClose: () => closed++,
      initialPlacement: DockableToolbarPlacement(
        offset: Offset.zero,
        orientation: DockableToolbarOrientation.vertical,
        dockEdge: DockableToolbarDockEdge.right,
        tabOf: tabOf,
        tabIndex: tabOf == null ? 0 : 1,
      ),
      builder: (context, _) => Text("body $id"),
    );
    await tester.pumpWidget(
      _themed(
        DockableToolbarSurface(
          tabbedPanels: true,
          toolbars: [
            panel("Color"),
            panel("Layers", tabOf: "Color"),
          ],
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(StudioTabLabel), findsNWidgets(2));
    await tester.tap(find.text("Layers"));
    await tester.pumpAndSettle();
    expect(find.text("body Layers"), findsOneWidget);
    await tester.tap(find.byTooltip("Close Layers"));
    expect(closed, 1);
    await tester.tap(find.byTooltip("Collapse Color"));
    await tester.pumpAndSettle();
    expect(find.byTooltip("Expand Color"), findsOneWidget);
    expect(find.byType(StudioIconView), findsNWidgets(2));
    // A collapsed panel shows the chevron that collapsed it, on its side.
    final open = find.descendant(
      of: find.byTooltip("Expand Color"),
      matching: find.byType(StudioIconView),
    );
    expect(tester.widget<StudioIconView>(open).icon, StudioIcon.chevronDown);
    expect(
      tester
          .widget<RotatedBox>(
            find.ancestor(of: open, matching: find.byType(RotatedBox)).first,
          )
          .quarterTurns,
      3,
    );
  });

  testWidgets("a document tab shows a dot until the pointer is over it", (
    tester,
  ) async {
    var selected = 0;
    var closed = 0;
    await tester.pumpWidget(
      _themed(
        Align(
          child: StudioDocumentTab(
            title: "one",
            selected: false,
            marked: true,
            italic: true,
            unsaved: true,
            onSelect: () => selected++,
            onClose: () => closed++,
            closeLabel: "Close one",
            tooltips: (
              (child) => Tooltip(message: "Close one", child: child),
              (child) => Tooltip(message: "Not saved", child: child),
            ),
          ),
        ),
      ),
    );
    expect(find.byTooltip("Not saved"), findsOneWidget);
    await tester.tap(find.text("one"));
    expect(selected, 1);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(
      location: tester.getCenter(find.byTooltip("Not saved")),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip("Close one"));
    expect(closed, 1);
    await tester.tap(find.text("one"), buttons: kMiddleMouseButton);
    expect(closed, 2);
  });

  testWidgets("a slider says where it was left", (tester) async {
    var value = 5;
    final left = <int>[];
    await tester.pumpWidget(
      _themed(
        StatefulBuilder(
          builder: (context, setState) => Align(
            child: SizedBox(
              width: 216,
              child: StudioSlider(
                value: value,
                min: 0,
                max: 10,
                onChanged: (v) => setState(() => value = v),
                onChangeEnd: left.add,
              ),
            ),
          ),
        ),
      ),
    );
    final slider = find.byType(StudioSlider);
    await tester.tapAt(tester.getTopRight(slider) + const Offset(-8, 10));
    expect(left, [10]);
    await tester.drag(slider, const Offset(-60, 0));
    await tester.pumpAndSettle();
    expect(left, [10, value]);
  });

  testWidgets("a studio takes its own brightness", (tester) async {
    final settings = StudioSettings.shared = StudioSettings(
      MemoryKeyValueStore(),
    );
    addTearDown(() => StudioSettings.shared = null);
    late AmpedPalette seen;
    await tester.pumpWidget(
      MaterialApp(
        theme: ampedThemeData(
          brightness: Brightness.dark,
          tint: AmpedColors.accent,
        ),
        home: StudioTheme(
          child: Builder(
            builder: (context) {
              seen = context.amped;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    expect(seen.brightness, Brightness.dark);
    await settings.setBrightness(ThemeMode.light);
    await tester.pumpAndSettle();
    expect(seen.brightness, Brightness.light);
    expect(seen.background, AmpedPalette.light.background);
  });
}
