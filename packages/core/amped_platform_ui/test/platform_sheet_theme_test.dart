import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  testWidgets("an open sheet follows light and dark, opened from a page with "
      "a preview of its own", (tester) async {
    platformLookOverride.value = PlatformLook.material;
    addTearDown(() => platformLookOverride.value = null);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    late BuildContext page;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.light(),
        darkTheme: ThemeData.dark(),
        // As the phone app has it, above the navigator.
        builder: (context, child) => PlatformLookPreview(child: child!),
        // As the Preferences have it, inside the page.
        home: PlatformLookPreview(
          child: Scaffold(
            body: Builder(
              builder: (context) {
                page = context;
                return const SizedBox();
              },
            ),
          ),
        ),
      ),
    );
    showPlatformSheet<void>(
      context: page,
      builder: (_) => const SizedBox(height: 200, child: Text("inside")),
    ).ignore();
    await tester.pumpAndSettle();

    Brightness surface() => ThemeData.estimateBrightnessForColor(
      tester
          .widget<Material>(
            find
                .descendant(
                  of: find.byType(BottomSheet),
                  matching: find.byType(Material),
                )
                .first,
          )
          .color!,
    );

    expect(surface(), Brightness.light);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(surface(), Brightness.dark);
  });
}
