import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "pump.dart";

void main() {
  for (final look in PlatformLook.values) {
    testWidgets("a chosen ${look.name} icon button shows it", (tester) async {
      await pump(
        tester,
        look,
        PlatformIconButton(
          isSelected: true,
          icon: const Text("off"),
          selectedIcon: const Text("on"),
          onPressed: () {},
        ),
      );
      expect(find.text("on"), findsOneWidget);
      expect(find.text("off"), findsNothing);
    });

    testWidgets("${look.name} rows reorder", (tester) async {
      final moves = <(int, int)>[];
      await pump(
        tester,
        look,
        SizedBox(
          height: 300,
          child: PlatformReorderableListView.builder(
            itemCount: 2,
            onReorderItem: (from, to) => moves.add((from, to)),
            itemBuilder: (context, i) => SizedBox(
              key: ValueKey(i),
              height: 50,
              child: Text("row $i"),
            ),
          ),
        ),
      );
      expect(find.byType(ReorderableListView), findsOneWidget);
      expect(find.text("row 1"), findsOneWidget);
    });

    testWidgets("a ${look.name} field reports a tap outside", (tester) async {
      var outside = 0;
      await pump(
        tester,
        look,
        Column(
          children: [
            PlatformTextField(autofocus: true, onTapOutside: (_) => outside++),
            const SizedBox(height: 100, child: Text("elsewhere")),
          ],
        ),
      );
      await press(tester, find.text("elsewhere"));
      expect(outside, 1);
    });

    testWidgets("a ${look.name} form field starts filled and submits", (
      tester,
    ) async {
      String? sent;
      await pump(
        tester,
        look,
        PlatformTextFormField(
          initialValue: "12",
          decoration: const InputDecoration(suffixText: "ms"),
          onFieldSubmitted: (value) => sent = value,
        ),
      );
      expect(find.text("12"), findsOneWidget);
      expect(find.text("ms"), findsOneWidget);
      await tester.enterText(find.byType(EditableText), "30");
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(sent, "30");
    });
  }
}
