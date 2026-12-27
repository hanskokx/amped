import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:flutter_test/flutter_test.dart";
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";

import "pump.dart";

/// What a menu of each look is drawn with.
final Map<PlatformLook, Finder> _panels = {
  PlatformLook.fluent: find.byType(fluent.FlyoutContent),
  PlatformLook.drawnGlass: find.byType(GlassContainer),
};

void main() {
  for (final MapEntry(key: look, value: panel) in _panels.entries) {
    group(look.name, () {
      Widget button(
        List<String> done, {
        bool enabled = true,
      }) => PlatformPopupMenuButton<String>(
        tooltip: "more",
        onSelected: done.add,
        itemBuilder: (context) => [
          const PlatformPopupMenuItem(value: "a", child: Text("first")),
          const PlatformPopupMenuDivider(),
          PlatformPopupMenuItem(
            value: "b",
            enabled: enabled,
            child: const Text("second"),
          ),
        ],
      );

      testWidgets("the menu is the platform's own", (tester) async {
        final done = <String>[];
        await pump(tester, look, button(done));
        await press(tester, find.byType(PlatformPopupMenuButton<String>));
        expect(panel, findsOneWidget);
        expect(find.byType(PopupMenuItem<String>), findsNothing);
        await press(tester, find.text("second"));
        expect(done, ["b"]);
        expect(find.text("first"), findsNothing);
      });

      testWidgets("an item that is off does nothing", (tester) async {
        final done = <String>[];
        await pump(tester, look, button(done, enabled: false));
        await press(tester, find.byType(PlatformPopupMenuButton<String>));
        await press(tester, find.text("second"));
        expect(done, isEmpty);
      });

      testWidgets("a menu shown at a point returns the choice", (tester) async {
        String? chosen;
        await pump(
          tester,
          look,
          Builder(
            builder: (context) => TextButton(
              onPressed: () async => chosen = await showPlatformMenu<String>(
                context: context,
                position: const RelativeRect.fromLTRB(100, 100, 700, 1200),
                items: const [
                  PlatformPopupMenuItem(value: "a", child: Text("first")),
                ],
              ),
              child: const Text("open"),
            ),
          ),
        );
        await press(tester, find.text("open"));
        expect(panel, findsOneWidget);
        await press(tester, find.text("first"));
        expect(chosen, "a");
      });
    });
  }
}
