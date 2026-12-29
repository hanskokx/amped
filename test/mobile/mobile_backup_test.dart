import "package:amped/src/common/notice_kind.dart";
import "package:amped/src/mobile/mobile_backup.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  Future<BuildContext> pump(WidgetTester tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (built) {
            context = built;
            return const SizedBox();
          },
        ),
      ),
    );
    return context;
  }

  testWidgets("the warning answers with the button pressed", (tester) async {
    final context = await pump(tester);
    for (final (button, expected) in [("Restore", true), ("Cancel", false)]) {
      final answer = confirmRestore(context, "a.ampcfg");
      await tester.pumpAndSettle();
      expect(find.text("a.ampcfg"), findsOneWidget);
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      expect(await answer, expected);
    }
  });

  testWidgets("dismissing the warning means no", (tester) async {
    final answer = confirmRestore(await pump(tester), "a.ampcfg");
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(await answer, isFalse);
  });

  testWidgets("a notice closes, or quits where it offers that", (tester) async {
    final context = await pump(tester);
    var quits = 0;
    Future<void> show({required bool offersQuit}) => showNotice(
      context,
      (
        title: "Restart",
        kind: NoticeKind.restart,
        lines: const ["Open it again."],
        offersQuit: offersQuit,
      ),
      quit: () => quits++,
    );

    final closed = show(offersQuit: false);
    await tester.pumpAndSettle();
    expect(find.text("Quit Amped"), findsNothing);
    await tester.tap(find.text("Close"));
    await tester.pumpAndSettle();
    await closed;

    show(offersQuit: true).ignore();
    await tester.pumpAndSettle();
    await tester.tap(find.text("Quit Amped"));
    expect(quits, 1);
  });
}
