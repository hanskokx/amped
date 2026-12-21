import "package:amped/src/dialogs/remove_source_page.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  Future<List<bool>> pump(WidgetTester tester) async {
    final answers = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: RemoveSourcePage(
            question: "Remove Home?",
            onAnswer: answers.add,
          ),
        ),
      ),
    );
    return answers;
  }

  testWidgets("asks the question and answers Remove", (tester) async {
    final answers = await pump(tester);
    expect(find.text("Remove Home?"), findsOneWidget);
    await tester.tap(find.text("Remove"));
    expect(answers, [true]);
  });

  testWidgets("Cancel keeps the source", (tester) async {
    final answers = await pump(tester);
    await tester.tap(find.text("Cancel"));
    expect(answers, [false]);
  });
}
