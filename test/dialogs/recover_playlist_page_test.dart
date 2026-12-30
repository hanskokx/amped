import "package:amped/src/dialogs/recover_playlist_page.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  Future<List<bool>> pump(WidgetTester tester) async {
    final List<bool> answers = [];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(body: RecoverPlaylistPage(onAnswer: answers.add)),
      ),
    );
    return answers;
  }

  testWidgets("asks, and Recover answers yes", (tester) async {
    final List<bool> answers = await pump(tester);
    expect(
      find.text(
        "Amped did not save your playlist last time. Recover the changes?",
      ),
      findsOneWidget,
    );

    await tester.tap(find.text("Recover"));

    expect(answers, [true]);
  });

  testWidgets("Discard answers no", (tester) async {
    final List<bool> answers = await pump(tester);

    await tester.tap(find.text("Discard"));

    expect(answers, [false]);
  });

  testWidgets("going away answers neither", (tester) async {
    final List<bool> answers = await pump(tester);

    await tester.pumpWidget(const SizedBox());

    expect(answers, isEmpty);
  });

  testWidgets("its buttons have names for the log", (tester) async {
    await pump(tester);

    expect(
      tester
          .widget<PlatformFilledButton>(find.byType(PlatformFilledButton))
          .logName,
      "playlist.recover",
    );
    expect(
      tester
          .widget<PlatformTextButton>(find.byType(PlatformTextButton))
          .logName,
      "playlist.discardRecovery",
    );
  });
}
