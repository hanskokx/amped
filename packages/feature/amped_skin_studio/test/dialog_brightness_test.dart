import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:amped_skin_studio/src/panels/file_dialogs.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  testWidgets("a studio dialog has the studios' brightness", (tester) async {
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
    final answer = askToConfirm(
      opener,
      title: "Delete",
      body: "Sure?",
      confirm: "Yes",
      cancel: "No",
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(StudioDialogBox));
    expect(Theme.of(context).brightness, Brightness.light);
    await tester.tap(find.text("No"));
    await tester.pumpAndSettle();
    expect(await answer, isFalse);
  });
}
