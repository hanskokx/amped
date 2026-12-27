import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "pump.dart";

void main() {
  testWidgets("a Windows row takes its own colors and a long press", (
    tester,
  ) async {
    var held = 0;
    await pump(
      tester,
      PlatformLook.fluent,
      PlatformListTile(
        selected: true,
        selectedTileColor: const Color(0xff112233),
        textColor: const Color(0xff445566),
        title: const Text("title"),
        onTap: () {},
        onLongPress: () => held++,
      ),
    );
    final ink = DefaultTextStyle.of(tester.element(find.text("title")));
    expect(ink.style.color, const Color(0xff445566));
    final tile = tester.widget<fluent.ListTile>(find.byType(fluent.ListTile));
    expect(tile.tileColor!.resolve({}), const Color(0xff112233));
    await tester.longPress(find.text("title"));
    await settle(tester);
    expect(held, 1);
  });

  testWidgets("an upright divider is a hairline in Apple's look", (
    tester,
  ) async {
    for (final (look, thickness) in [
      (PlatformLook.drawnGlass, 0.0),
      (PlatformLook.material, null),
    ]) {
      await pump(
        tester,
        look,
        const SizedBox(
          height: 40,
          child: Row(children: [PlatformVerticalDivider(width: 9)]),
        ),
      );
      final divider = tester.widget<VerticalDivider>(
        find.byType(VerticalDivider),
      );
      expect(divider.thickness, thickness);
      expect(divider.width, 9);
    }
  });

  testWidgets(
    "a click on a Mac slider lands on a step, counted from the right in "
    "right-to-left text",
    (tester) async {
      final changes = <double>[];
      await pump(
        tester,
        PlatformLook.drawnGlass,
        Directionality(
          textDirection: TextDirection.rtl,
          child: Center(
            child: SizedBox(
              width: 220,
              child: PlatformSlider(
                value: 0,
                max: 100,
                divisions: 10,
                onChanged: changes.add,
              ),
            ),
          ),
        ),
      );
      final box = tester.getRect(find.byType(PlatformSlider));
      await tester.tapAt(Offset(box.left + 62, box.center.dy));
      await settle(tester);
      expect(changes.single, 70);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  for (final look in [PlatformLook.fluent, PlatformLook.drawnGlass]) {
    testWidgets("${look.name} segments with nothing to pick are greyed", (
      tester,
    ) async {
      await pump(
        tester,
        look,
        const PlatformSegmented(
          labels: ["one", "two"],
          selected: 0,
          onSelected: null,
        ),
      );
      final opacity = tester.widget<Opacity>(
        find
            .ancestor(of: find.text("one"), matching: find.byType(Opacity))
            .last,
      );
      expect(opacity.opacity, 0.45);
    });
  }

  for (final look in [PlatformLook.fluent, PlatformLook.drawnGlass]) {
    testWidgets("a ${look.name} menu by the right edge ends at its anchor", (
      tester,
    ) async {
      await pump(
        tester,
        look,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showPlatformMenu<String>(
              context: context,
              position: const RelativeRect.fromLTRB(860, 100, 20, 1200),
              items: const [
                CheckedPopupMenuItem(
                  value: "a",
                  checked: true,
                  child: Text("a rather long choice"),
                ),
              ],
            ),
            child: const Text("open"),
          ),
        ),
      );
      await press(tester, find.text("open"));
      final item = tester.getRect(find.text("a rather long choice"));
      expect(item.right, lessThanOrEqualTo(880));
    });
  }
}
