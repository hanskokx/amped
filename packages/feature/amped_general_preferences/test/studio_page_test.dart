import "package:amped_general_preferences/amped_general_preferences.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  testWidgets("the studios' brightness and themes are picked and credited", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final settings = StudioSettings(MemoryKeyValueStore());
    final opened = <Uri>[];
    var picked =
        '{"name": "Mine", "type": "dark", '
        '"colors": {"editor.background": "#000000"}}';
    final spec = studioPageSpec(
      settings: settings,
      open: opened.add,
      pick: () async => (name: "file", text: picked),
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
    expect(find.text("Match Amped"), findsOneWidget);
    // The same picker as the app's theme, drawn as code.
    await tester.tap(find.byKey(const ValueKey(("themeMode", "light"))));
    await tester.pumpAndSettle();
    expect(settings.brightness, ThemeMode.light);

    expect(find.textContaining("Victoria Drake"), findsNothing);
    Future<void> pick(Brightness brightness, String name) async {
      await tester.tap(
        find.byKey(ValueKey(("select", "${brightness.name}Theme"))),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(name).last);
      await tester.pumpAndSettle();
    }

    // Each theme shows a sample in its own colors.
    Color? sample(Brightness brightness) => tester
        .widget<ColoredBox>(
          find.byKey(ValueKey(("themePreview", brightness))),
        )
        .color;
    expect(sample(Brightness.light), AmpedPalette.light.code);

    await pick(Brightness.dark, "Kabukichō");
    expect(
      sample(Brightness.dark),
      EditorTheme.builtIn.singleWhere((t) => t.id == "kabukicho").background,
    );
    expect(settings.themeId(Brightness.dark), "kabukicho");
    await tester.tap(find.textContaining("Victoria Drake"));
    await tester.pumpAndSettle();
    expect(opened.single.toString(), contains("kabukicho-vscode"));
    await pick(Brightness.light, "Solarized Light");
    // The credit is a pill as wide as the preview over it.
    expect(
      tester
          .getSize(
            find.ancestor(
              of: find.textContaining("Ethan Schoonover"),
              matching: find.byType(PlatformTextButton),
            ),
          )
          .width,
      tester
          .getSize(
            find.byKey(const ValueKey(("themePreview", Brightness.light))),
          )
          .width,
    );
    // Each credit is with its own theme, not listed after both.
    expect(
      tester.getTopLeft(find.textContaining("Ethan Schoonover")).dy,
      lessThan(
        tester
            .getTopLeft(find.byKey(const ValueKey(("select", "darkTheme"))))
            .dy,
      ),
    );
    expect(settings.themeId(Brightness.light), "solarized-light");

    await tester.tap(find.text("Import theme…"));
    await tester.pumpAndSettle();
    expect(settings.themeFor(Brightness.dark)?.name, "Mine");
    await tester.tap(find.text("Remove Mine"));
    await tester.pumpAndSettle();
    expect(settings.imported, isEmpty);
    picked = "nonsense";
    await tester.tap(find.text("Import theme…"));
    await tester.pumpAndSettle();
    expect(find.text("That file couldn't be read as a theme."), findsOneWidget);
  });
}
