import "package:amped/src/app/backup_actions.dart";
import "package:amped/src/dialogs/restore_backup_page.dart";
import "package:amped/src/dialogs/restore_result_page.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

Widget app(Widget child) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  testWidgets("the warning says what is removed and when, cancel focused", (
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

    expect(find.text("Restore this backup?"), findsOneWidget);
    expect(find.textContaining("will be removed"), findsOneWidget);
    expect(find.textContaining("next time it opens"), findsOneWidget);
    expect(find.textContaining("sign in to your servers"), findsOneWidget);
    expect(find.byType(DialogHero), findsOneWidget);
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

  testWidgets("in a window the buttons sit at the bottom, even when small", (
    tester,
  ) async {
    Future<void> show(double height) => tester.pumpWidget(
      app(
        Center(
          child: SizedBox(
            width: 420,
            height: height,
            child: RestoreBackupPage(
              details: "a.ampcfg",
              fill: true,
              onAnswer: (_) {},
            ),
          ),
        ),
      ),
    );

    await show(500);
    expect(
      tester.getRect(find.byType(RestoreBackupPage)).bottom -
          tester.getRect(find.byType(PlatformFilledButton)).bottom,
      lessThan(24),
    );

    // Too short for the text, which scrolls rather than overflowing.
    await show(220);
    expect(tester.takeException(), isNull);
    expect(find.text("Restore").hitTestable(), findsOneWidget);
  });

  testWidgets("a result is headed by what happened", (tester) async {
    Future<void> show(NoticeKind kind, {bool fill = false}) =>
        tester.pumpWidget(
          app(
            RestoreResultPage(
              title: "Heading",
              kind: kind,
              lines: const ["one"],
              fill: fill,
              onClose: () {},
            ),
          ),
        );
    IconData icon() => tester.widget<DialogHero>(find.byType(DialogHero)).icon;

    await show(NoticeKind.restart);
    expect(find.text("Heading"), findsOneWidget);
    expect(icon(), Icons.restart_alt);
    expect(find.text("Close"), findsOneWidget);
    await show(NoticeKind.done);
    expect(icon(), Icons.check_circle_outline);
    await show(NoticeKind.failed, fill: true);
    expect(icon(), Icons.error_outline);
    expect(
      tester.getRect(find.byType(RestoreResultPage)).bottom -
          tester.getRect(find.byType(PlatformTextButton)).bottom,
      lessThan(24),
    );
  });

  testWidgets("the result lists its lines and offers to quit", (tester) async {
    var quit = false;
    var closed = false;
    await tester.pumpWidget(
      app(
        RestoreResultPage(
          title: "Heading",
          kind: NoticeKind.restart,
          lines: const ["one", "two"],
          onClose: () => closed = true,
          onQuit: () => quit = true,
        ),
      ),
    );

    expect(find.text("one"), findsOneWidget);
    expect(find.text("two"), findsOneWidget);
    await tester.tap(find.text("Quit Amped"));
    await tester.tap(find.text("Later"));
    expect([quit, closed], [true, true]);
  });
}
