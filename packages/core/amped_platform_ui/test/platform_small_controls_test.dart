import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:cupertino_ui/cupertino_ui.dart";
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "pump.dart";

void main() {
  for (final look in PlatformLook.values) {
    final windows = look == PlatformLook.fluent;
    final apple = look == PlatformLook.drawnGlass;

    testWidgets("a tooltip is ${look.name}'s", (tester) async {
      await pump(
        tester,
        look,
        const PlatformTooltip(message: "hint", child: Text("thing")),
      );
      expect(
        find.byType(fluent.Tooltip),
        windows ? findsOneWidget : findsNothing,
      );
      expect(find.byType(Tooltip), windows ? findsNothing : findsOneWidget);
      expect(find.text("thing"), findsOneWidget);
    });

    testWidgets("a scrollbar is ${look.name}'s", (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await pump(
        tester,
        look,
        SizedBox(
          height: 100,
          child: PlatformScrollbar(
            controller: controller,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: controller,
              child: const SizedBox(height: 400),
            ),
          ),
        ),
      );
      expect(
        find.byType(fluent.Scrollbar),
        windows ? findsOneWidget : findsNothing,
      );
      expect(
        find.byType(CupertinoScrollbar),
        apple ? findsOneWidget : findsNothing,
      );
    });

    testWidgets("chips are ${look.name}'s and toggle", (tester) async {
      var selected = false;
      await pump(
        tester,
        look,
        Column(
          children: [
            const PlatformChip(label: Text("done")),
            StatefulBuilder(
              builder: (context, set) => PlatformFilterChip(
                label: const Text("boost"),
                selected: selected,
                onSelected: (value) => set(() => selected = value),
              ),
            ),
          ],
        ),
      );
      expect(find.text("done"), findsOneWidget);
      expect(
        find.byType(FilterChip),
        windows || apple ? findsNothing : findsOneWidget,
      );
      expect(
        find.byType(fluent.ToggleButton),
        windows ? findsOneWidget : findsNothing,
      );
      await press(tester, find.text("boost"));
      expect(selected, isTrue);
      await press(tester, find.text("boost"));
      expect(selected, isFalse);
    });

    testWidgets("tabs are ${look.name}'s and switch pages", (tester) async {
      await pump(
        tester,
        look,
        const PlatformTabController(
          length: 2,
          child: Column(
            children: [
              PlatformTabBar(
                tabs: [
                  PlatformTab(text: "one"),
                  PlatformTab(text: "two"),
                ],
              ),
              SizedBox(
                height: 100,
                child: PlatformTabView(
                  children: [Text("first"), Text("second")],
                ),
              ),
            ],
          ),
        ),
      );
      expect(
        find.byType(TabBar),
        windows || apple ? findsNothing : findsOneWidget,
      );
      expect(
        find.byType(fluent.ToggleButton),
        windows ? findsNWidgets(2) : findsNothing,
      );
      await press(tester, find.text("two"));
      expect(find.text("second"), findsOneWidget);
    });
  }
}
