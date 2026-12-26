import "package:amped_library_browser/src/screens/library_view_columns.dart";
import "package:amped_library_browser/src/screens/panel_look_row.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  for (final look in PlatformLook.values) {
    testWidgets("${look.name} picks a panel's look from three pictures", (
      tester,
    ) async {
      final picked = <PanelLook>[];
      await tester.pumpWidget(
        MaterialApp(
          home: PlatformLookScope(
            look: look,
            child: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 340,
                  child: PanelLookRow(
                    panel: "albums",
                    label: "Music albums with a long name",
                    icon: Icons.album,
                    value: PanelLook.list,
                    nameOf: (value) => value.name,
                    onChanged: picked.add,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      // One row, not three.
      expect(
        tester.getSize(find.byType(PanelLookRow)).height,
        lessThanOrEqualTo(64),
      );
      for (final value in PanelLook.values) {
        expect(find.byTooltip(value.name), findsOneWidget);
      }
      await tester.tap(
        find.byKey(const ValueKey(("panelLook", "albums", "covers"))),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(picked, [PanelLook.covers]);
      expect(tester.takeException(), isNull);
    });
  }
}
