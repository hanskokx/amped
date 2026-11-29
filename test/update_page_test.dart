import "package:amped/src/app/amped_dialog.dart";
import "package:amped/src/dialogs/update_page.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_update_checker/amped_update_checker.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  const compare = "https://github.com/hanskokx/amped/compare/v0.1.1...v0.1.2";

  Future<List<Uri>> pump(WidgetTester tester, UpdateInfo release) async {
    final opened = <Uri>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: UpdatePage(
            release: release,
            onAnswer: (_) {},
            onOpenLink: opened.add,
          ),
        ),
      ),
    );
    return opened;
  }

  test("the window has a fixed size", () {
    expect(AmpedDialog.update.resizable, isFalse);
    expect(AmpedDialog.update.size, const Size(620, 520));
  });

  testWidgets("shows every version's notes, newest first, under its number", (
    tester,
  ) async {
    await pump(
      tester,
      const UpdateInfo(
        version: "0.1.2",
        notes: "Newest.",
        history: [(version: "0.1.1", notes: "Older.")],
      ),
    );

    expect(
      find.text(
        "Amped 0.1.2\n\nNewest.\n\n\nAmped 0.1.1\n\nOlder.",
        findRichText: true,
      ),
      findsOneWidget,
    );
  });

  testWidgets("a web address in the notes opens when clicked", (tester) async {
    final opened = await pump(
      tester,
      const UpdateInfo(version: "0.1.2", notes: "$compare."),
    );

    // The text starts with the address; the full stop is not part of it.
    final text = find.text("$compare.", findRichText: true);
    await tester.tapAt(tester.getTopLeft(text) + const Offset(20, 8));
    await tester.pump(const Duration(seconds: 1));

    expect(opened, [Uri.parse(compare)]);
  });
}
