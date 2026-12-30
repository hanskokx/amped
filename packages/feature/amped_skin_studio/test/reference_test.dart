import "dart:io";

import "package:amped_maki/amped_maki_core.dart";
import "package:amped_shared_ui/design.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/src/generated/skin_studio_localizations.dart";
import "package:amped_skin_studio/src/panels/reference_panel.dart";
import "package:amped_skin_studio/src/panels/sheet_figure.dart";
import "package:amped_skin_studio/src/reference/reference_library.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ReferenceLibrary library;

  setUpAll(() async {
    library = await ReferenceLibrary.load(rootBundle, "xx");
  });

  test("every guide is listed and loads with a title", () {
    final files = Directory(
      "assets/guides/en",
    ).listSync().map((f) => f.uri.pathSegments.last.replaceAll(".md", ""));
    expect(files.toSet(), guideIds.toSet());
    expect(library.guides.map((g) => g.title), everyElement(isNotEmpty));
  });

  test("every Maki example in the guides compiles", () {
    final blocks = RegExp(r"```maki\n(.*?)```", dotAll: true);
    var count = 0;
    for (final guide in library.guides) {
      for (final match in blocks.allMatches(guide.markdown)) {
        count++;
        final result = analyzeMaki(
          MakiMemorySources({"a.m": match.group(1)!}),
          "a.m",
        );
        expect(
          result.diagnostics.map((d) => "${d.line}: ${d.message}"),
          isEmpty,
          reason: "${guide.id}:\n${match.group(1)}",
        );
      }
    }
    expect(count, greaterThan(5));
  });

  test("every link between guides leads to a guide", () {
    final links = RegExp(r"\]\(([^)]+)\)");
    for (final guide in library.guides) {
      for (final match in links.allMatches(guide.markdown)) {
        expect(library.guide(match.group(1)!), isNotNull, reason: guide.id);
      }
    }
  });

  test("every class of the language is described", () {
    for (final c in makiClasses.values) {
      expect(library.describeClass(c.name), isNotNull, reason: c.name);
    }
  });

  test("every description is of a member a class declares", () {
    final declared = {
      for (final c in makiClasses.values)
        for (final m in c.members.values) "${c.name}.${m.name}".toLowerCase(),
    };
    final written = File("assets/reference/en/members.json").readAsStringSync();
    final keys = RegExp(
      r'^  "([^"]+)":',
      multiLine: true,
    ).allMatches(written).map((m) => m.group(1)!.toLowerCase()).toList();
    expect(keys, isNotEmpty);
    expect(keys.where((k) => !declared.contains(k)), isEmpty);
    expect(library.describe("guiobject", "SHOW"), isNotNull);
    expect(library.describe("GuiObject", "nothing"), isNull);
  });

  Future<void> pump(WidgetTester tester) async {
    // A string cached outside the test's clock would never arrive in it.
    rootBundle.clear();
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [SkinStudioLocalizations.delegate],
        home: Scaffold(body: ReferencePanel()),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets("a guide opens, links on to another and goes back", (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text("Anatomy of a script"));
    await tester.pumpAndSettle();
    final link = find.textContaining("Events and handlers", findRichText: true);
    await tester.ensureVisible(link);
    await tester.pumpAndSettle();
    await tester.tapOnText(find.textRange.ofSubstring("Events and handlers"));
    await tester.pumpAndSettle();
    expect(
      find.textContaining("Writing a handler", findRichText: true),
      findsOneWidget,
    );
    await tester.tap(find.text("All guides"));
    await tester.pumpAndSettle();
    expect(find.text("Drawers"), findsOneWidget);
  });

  testWidgets("the search filters the guides and the classes", (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(AmpedTextField), "no such words here");
    await tester.pumpAndSettle();
    expect(find.text("Nothing in the reference matches."), findsOneWidget);
    await tester.tap(find.text("Classes"));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(AmpedTextField), "gotoTarget");
    await tester.pumpAndSettle();
    // The list says which classes have it, and the class's article what for.
    await tester.tap(find.textContaining("gotoTarget").last);
    await tester.pumpAndSettle();
    expect(
      find.textContaining(
        "Starts moving toward the targets; onTargetReached follows.",
        findRichText: true,
      ),
      findsOneWidget,
    );
    await tester.tap(find.text("All classes"));
    await tester.pumpAndSettle();
    expect(find.byType(AmpedTextField), findsOneWidget);
  });
  test("every bitmap with pieces has a picture in the classic guides", () {
    final shown = {
      for (final id in classicGuideIds)
        for (final part in guideParts(library.guide(id)!.markdown)) ?part.sheet,
    };
    // The extended digits are told with the plain ones, which the starter has.
    expect(shown, classicSpriteSheets.toSet()..remove("nums_ex"));
  });

  test("the classic guides tell how to make the picture for no cover", () {
    expect(
      library.guide("classic-other-windows")!.markdown,
      allOf(contains("notfound.bmp"), contains("New file")),
    );
  });

  testWidgets("a classic skin has its own guides, with pictures to point at", (
    tester,
  ) async {
    rootBundle.clear();
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [SkinStudioLocalizations.delegate],
        home: Scaffold(body: ReferencePanel(kind: SkinKind.classic)),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(find.text("Classes"), findsNothing);
    expect(find.text("Drawers"), findsNothing);
    await tester.tap(find.text("The main window"));
    await tester.pumpAndSettle();
    expect(find.byType(SheetFigure), findsWidgets);
    expect(find.text("cbuttons.bmp, 136 × 36"), findsOneWidget);
    final play = find.text("Cbuttons · play");
    await tester.ensureVisible(play.first);
    await tester.pumpAndSettle();
    await tester.tap(play.first);
    await tester.pump();
    await tester.tap(play.first);
    await tester.pump();

    // The piece clicked on the picture is the row marked in the list.
    bool marked(String label) =>
        tester
            .widget<ColoredBox>(
              find
                  .ancestor(
                    of: find.text(label).first,
                    matching: find.byType(ColoredBox),
                  )
                  .first,
            )
            .color !=
        Colors.transparent;

    final picture = find.bySemanticsLabel("The pieces of cbuttons.bmp").first;
    await tester.ensureVisible(picture);
    await tester.pumpAndSettle();
    final box = tester.getRect(picture);
    // The play button starts 23 pixels into the 136 of the bitmap.
    final onPlay = box.topLeft + const Offset(30, 8) * (box.width / 136);
    await tester.tapAt(onPlay);
    await tester.pumpAndSettle();
    expect(marked("Cbuttons · play"), isTrue);
    expect(marked("Cbuttons · pause"), isFalse);
    await tester.tapAt(onPlay);
    await tester.pumpAndSettle();
    expect(marked("Cbuttons · play"), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets("a member's signature is colored", (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: SkinStudioLocalizations.localizationsDelegates,
        home: Material(child: ReferencePanel()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text("Classes"));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), "onAccelerator");
    await tester.pumpAndSettle();
    await tester.tap(find.text("System"));
    await tester.pumpAndSettle();

    final colors = <String, Color?>{};
    for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
      text.text.visitChildren((span) {
        if (span is TextSpan && span.text != null) {
          colors.putIfAbsent(span.text!, () => span.style?.color);
        }
        return true;
      });
    }
    expect(colors["onAccelerator"], AmpedColors.syntax["builtin"]);
    expect(colors["string"], AmpedColors.syntax["type"]);
  });
}
