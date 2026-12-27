import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "pump.dart";

void main() {
  for (final look in PlatformLook.values) {
    final windows = look == PlatformLook.fluent;

    testWidgets("a list row is ${look.name}'s and answers", (tester) async {
      var taps = 0;
      var holds = 0;
      await pump(
        tester,
        look,
        SizedBox(
          width: 320,
          child: PlatformListTile(
            leading: const Icon(Icons.undo),
            title: const Text("a title far too long to fit on a narrow row"),
            subtitle: const Text("and what there is to say about it"),
            trailing: const Icon(Icons.redo),
            selected: true,
            onTap: () => taps++,
            onLongPress: () => holds++,
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        find.byType(fluent.ListTile),
        windows ? findsOneWidget : findsNothing,
      );
      expect(find.byType(ListTile), windows ? findsNothing : findsOneWidget);
      await press(tester, find.textContaining("a title"));
      expect(taps, 1);
      await tester.longPress(find.textContaining("a title"));
      await settle(tester);
      expect(holds, 1);
    });

    testWidgets("a disabled ${look.name} row does nothing", (tester) async {
      var taps = 0;
      await pump(
        tester,
        look,
        PlatformListTile(
          title: const Text("off"),
          enabled: false,
          onTap: () => taps++,
        ),
      );
      await press(tester, find.text("off"));
      expect(taps, 0);
    });
  }

  for (final (look, centered) in [
    (PlatformLook.drawnGlass, true),
    (PlatformLook.fluent, false),
  ]) {
    test("${look.name}'s app bar is flat", () {
      final theme = platformTheme(look, ThemeData.dark());
      expect(theme.appBarTheme.centerTitle, centered);
      expect(theme.appBarTheme.scrolledUnderElevation, 0);
    });
  }
}
