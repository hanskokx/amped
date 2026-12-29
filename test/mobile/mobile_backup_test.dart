import "dart:async";

import "package:amped/src/app/backup_actions.dart";
import "package:amped/src/mobile/mobile_backup.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  late BuildContext context;

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (inner) {
          context = inner;
          return const Scaffold();
        },
      ),
    ),
  );

  testWidgets("the phone asks before it restores", (tester) async {
    await pump(tester);
    final restore = confirmRestore(context, "from today");
    await tester.pumpAndSettle();

    await tester.tap(find.text("Restore"));
    await tester.pumpAndSettle();

    expect(await restore, isTrue);
  });

  testWidgets("dismissing the question means no", (tester) async {
    await pump(tester);
    final restore = confirmRestore(context, "from today");
    await tester.pumpAndSettle();

    await tester.tap(find.text("Cancel"));
    await tester.pumpAndSettle();

    expect(await restore, isFalse);
  });

  testWidgets("a restore that needs a restart offers to quit", (tester) async {
    await pump(tester);
    var quit = 0;
    unawaited(
      showNotice(
        context,
        (
          title: "t",
          kind: NoticeKind.restart,
          lines: ["reopen"],
          offersQuit: true,
        ),
        quit: () => quit++,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text("Quit Amped"));

    expect(quit, 1);
  });

  testWidgets("a notice closes", (tester) async {
    await pump(tester);
    final shown = showNotice(context, (
      title: "t",
      kind: NoticeKind.done,
      lines: ["finished"],
      offersQuit: false,
    ));
    await tester.pumpAndSettle();
    expect(find.text("finished"), findsOneWidget);

    await tester.tap(find.text("Close"));
    await tester.pumpAndSettle();
    await shown;

    expect(find.text("finished"), findsNothing);
  });
}
