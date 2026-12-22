import "package:amped/src/dialogs/clear_library_page.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  Future<List<bool>> pump(WidgetTester tester, {bool watch = false}) async {
    final answers = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: ClearLibraryPage(watchFolders: watch, onAnswer: answers.add),
        ),
      ),
    );
    return answers;
  }

  testWidgets("asks the question and answers Clear", (tester) async {
    final answers = await pump(tester);
    final text = lookupAppLocalizations(const Locale("en"));
    expect(find.text(text.mlClearLibraryConfirm), findsOneWidget);
    await tester.tap(find.text(text.mlClearLibrary));
    expect(answers, [true]);
  });

  testWidgets("Cancel keeps the library", (tester) async {
    final answers = await pump(tester);
    final text = lookupAppLocalizations(const Locale("en"));
    await tester.tap(find.text(text.cancel));
    expect(answers, [false]);
  });

  testWidgets("mentions watched folders when they are watched", (
    tester,
  ) async {
    final text = lookupAppLocalizations(const Locale("en"));
    await pump(tester, watch: true);
    expect(find.text(text.mlClearLibraryConfirmWatchFolders), findsOneWidget);
    await pump(tester);
    expect(find.text(text.mlClearLibraryConfirmWatchFolders), findsNothing);
  });
}
