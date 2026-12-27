import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "pump.dart";

void main() {
  for (final look in PlatformLook.values) {
    group("$look", () {
      testWidgets("a disabled tab cannot be picked", (tester) async {
        await pump(
          tester,
          look,
          const SizedBox(
            height: 300,
            child: PlatformTabController(
              length: 2,
              child: Column(
                children: [
                  PlatformTabBar(
                    tabs: [
                      PlatformTab(text: "one"),
                      PlatformTab(text: "two", enabled: false),
                    ],
                  ),
                  Expanded(
                    child: PlatformTabView(
                      physics: NeverScrollableScrollPhysics(),
                      children: [Text("first page"), Text("second page")],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        final controller = DefaultTabController.of(
          tester.element(find.byType(PlatformTabBar)),
        );

        await press(tester, find.text("two"));
        expect(controller.index, 0);
        expect(find.text("first page"), findsOneWidget);
        expect(find.text("second page"), findsNothing);

        await tester.drag(
          find.text("one").first,
          const Offset(600, 0),
          warnIfMissed: false,
        );
        await settle(tester);
        expect(controller.index, 0);
        expect(tester.takeException(), isNull);
      });

      testWidgets("a disabled tab is faded", (tester) async {
        await pump(
          tester,
          look,
          const PlatformTabController(
            length: 2,
            child: PlatformTabBar(
              tabs: [
                PlatformTab(text: "one"),
                PlatformTab(text: "two", enabled: false),
              ],
            ),
          ),
        );
        bool faded(String label) {
          final button = find.ancestor(
            of: find.text(label),
            matching: find.byWidgetPredicate(
              (widget) => widget.runtimeType.toString() == "ToggleButton",
            ),
          );
          if (button.evaluate().isNotEmpty) {
            return (tester.widget(button.first) as dynamic).onChanged == null;
          }
          return find
              .ancestor(
                of: find.text(label).first,
                matching: find.byWidgetPredicate(
                  (widget) => widget is Opacity && widget.opacity < 1,
                ),
              )
              .evaluate()
              .isNotEmpty;
        }

        expect(faded("two"), isTrue);
        expect(faded("one"), isFalse);
      });
    });
  }
}
