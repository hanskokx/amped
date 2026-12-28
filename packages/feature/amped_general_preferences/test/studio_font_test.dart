import "dart:io";

import "package:amped_general_preferences/amped_general_preferences.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  testWidgets("the editor's font is searched, grouped, loaded and set", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final settings = StudioSettings(
      MemoryKeyValueStore(),
      scan: () async => const [
        (family: "Arial", kind: FontKind.sansSerif),
        (family: "Menlo", kind: FontKind.monospaced),
      ],
    );
    final bytes = File("../../core/amped_theme/fonts/Inter-Regular.ttf")
        .readAsBytesSync();
    final spec = studioPageSpec(
      settings: settings,
      pickFont: () async => (name: "Inter.ttf", bytes: bytes),
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => spec.builder(context, active: true),
          ),
        ),
      ),
    );
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    final picker = find.byKey(const ValueKey("fontPicker"));
    await tap(picker);
    // Monospaced first and open; the other groups closed.
    expect(find.text("Menlo"), findsOneWidget);
    expect(find.text("Arial"), findsNothing);
    await tap(find.text("Sans serif"));
    expect(find.text("Arial"), findsOneWidget);
    // As drawn, after the theme's text is merged in.
    final drawn = tester.widget<RichText>(
      find.descendant(
        of: find.text("Arial"),
        matching: find.byType(RichText),
      ),
    );
    expect(drawn.text.style?.fontFamily, "Arial");

    // A search looks through all of them.
    await tap(find.text("Sans serif"));
    Finder field(Key key) => find.descendant(
      of: find.byKey(key),
      matching: find.byType(EditableText),
    );
    await tester.enterText(field(const ValueKey("fontSearch")), "ari");
    await tester.pumpAndSettle();
    expect(find.text("Menlo"), findsNothing);
    await tap(find.text("Arial"));
    expect(settings.font.family, "Arial");

    await tap(picker);
    await tap(find.text("Load a font file…"));
    expect(settings.font.family, "Inter");
    expect(settings.loadedFonts, {"Inter.ttf": "Inter"});

    // A loaded font is listed first, and removing it lets go of it.
    await tap(picker);
    await tap(find.byTooltip("Remove Inter"));
    expect(settings.loadedFonts, isEmpty);
    expect(settings.font.family, isNull);

    await tap(find.byKey(const ValueKey(("select", "fontSize"))));
    await tap(find.text("16").last);
    expect(settings.font.size, 16);
    await tap(find.byKey(const ValueKey(("select", "lineHeight"))));
    await tap(find.text("1.5").last);
    expect(settings.font.lineHeight, 1.5);
    await tap(find.text("Ligatures"));
    expect(settings.font.ligatures, isTrue);
    await tap(find.byKey(const ValueKey(("select", "letterSpacing"))));
    await tap(find.text("0.5").last);
    expect(settings.font.letterSpacing, 0.5);
    await tester.enterText(field(const Key("fontFeatures")), "ss01 zero");
    await tester.pumpAndSettle();
    expect(settings.font.features, "ss01 zero");
    // Loading a font lays the text out again, which takes a frame more.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  });
}
