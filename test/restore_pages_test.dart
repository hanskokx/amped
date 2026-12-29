import "package:amped/src/dialogs/restore_backup_page.dart";
import "package:amped/src/dialogs/restore_result_page.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

Widget app(Widget child) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  testWidgets("the warning says what is overwritten, cancel focused", (
    tester,
  ) async {
    bool? answer;
    await tester.pumpWidget(
      app(
        RestoreBackupPage(
          details: "Backup from today",
          onAnswer: (value) => answer = value,
        ),
      ),
    );

    expect(find.textContaining("overwritten"), findsOneWidget);
    expect(find.text("Backup from today"), findsOneWidget);
    final cancel = tester.widget<PlatformTextButton>(
      find.ancestor(
        of: find.text("Cancel"),
        matching: find.byType(PlatformTextButton),
      ),
    );
    expect(cancel.autofocus, isTrue);

    await tester.tap(find.text("Restore"));
    expect(answer, isTrue);
  });

  testWidgets("the result lists its lines and offers to quit", (tester) async {
    var quit = false;
    var closed = false;
    await tester.pumpWidget(
      app(
        RestoreResultPage(
          lines: const ["one", "two"],
          onClose: () => closed = true,
          onQuit: () => quit = true,
        ),
      ),
    );

    expect(find.text("one"), findsOneWidget);
    expect(find.text("two"), findsOneWidget);
    await tester.tap(find.text("Quit"));
    await tester.tap(find.text("Close"));
    expect([quit, closed], [true, true]);
  });
}
