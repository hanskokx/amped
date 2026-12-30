import "package:amped_shared_ui/design.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  testWidgets("a studio menu has the studios' brightness", (tester) async {
    final settings = StudioSettings(MemoryKeyValueStore());
    await settings.setBrightness(ThemeMode.light);
    StudioSettings.shared = settings;
    addTearDown(() => StudioSettings.shared = null);
    late BuildContext opener;
    await tester.pumpWidget(
      MaterialApp(
        theme: ampedThemeData(
          brightness: Brightness.dark,
          tint: AmpedColors.accent,
        ),
        home: Builder(
          builder: (context) {
            opener = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    final menu = showStudioMenu<int>(
      context: opener,
      at: Offset.zero,
      entries: const [],
      barrierLabel: "close",
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(StudioMenuBox<int>));
    expect(Theme.of(context).brightness, Brightness.light);
    await tester.tapAt(const Offset(700, 500));
    await tester.pumpAndSettle();
    await menu;
  });
}
