import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "pump.dart";

void main() {
  for (final look in PlatformLook.values) {
    testWidgets("a page arrives ${look.name}'s way", (tester) async {
      late Route<void> route;
      await pump(
        tester,
        look,
        Builder(
          builder: (context) {
            route = platformPageRoute<void>(
              context: context,
              builder: (_) => const Text("page"),
              fullscreenDialog: true,
            );
            return TextButton(
              onPressed: () => Navigator.of(context).push(route),
              child: const Text("go"),
            );
          },
        ),
      );
      expect(
        route,
        look == PlatformLook.fluent
            ? isA<fluent.FluentPageRoute<void>>()
            : isA<MaterialPageRoute<void>>(),
      );
      expect((route as PageRoute<void>).fullscreenDialog, isTrue);
      await press(tester, find.text("go"));
      expect(find.text("page"), findsOneWidget);
    });
  }
}
