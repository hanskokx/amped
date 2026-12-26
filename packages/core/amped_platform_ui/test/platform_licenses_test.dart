import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  setUpAll(() {
    LicenseRegistry.addLicense(() async* {
      yield const LicenseEntryWithLineBreaks(
        ["a_package"],
        "Do as you like with it.",
      );
    });
  });

  for (final look in PlatformLook.values) {
    testWidgets("${look.name} lists the packages and opens one's license", (
      tester,
    ) async {
      platformLookOverride.value = look;
      addTearDown(() => platformLookOverride.value = null);
      await tester.pumpWidget(
        const MaterialApp(
          home: PlatformLicensePage(
            applicationName: "Named",
            applicationVersion: "1.2",
          ),
        ),
      );
      for (var frame = 0; frame < 5; frame++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.text("Named"), findsOneWidget);
      expect(find.text("1.2"), findsOneWidget);
      final row = find.widgetWithText(PlatformListTile, "a_package");
      expect(row, findsOneWidget);
      await tester.tap(row);
      for (var frame = 0; frame < 5; frame++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.text("Do as you like with it."), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
