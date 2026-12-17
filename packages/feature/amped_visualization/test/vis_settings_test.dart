import "package:amped_l10n/amped_l10n.dart";
import "package:amped_vis/amped_vis.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:amped_visualization/src/generated/visualization_localizations.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  Future<void> show(
    WidgetTester tester,
    VisModule module, {
    VoidCallback? onChanged,
  }) async {
    tester.view
      ..physicalSize = const Size(420, 560)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          VisualizationLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: VisSettings(module: module, onChanged: onChanged ?? () {}),
          ),
        ),
      ),
    );
  }

  testWidgets("a preset without controls still switches its title", (
    tester,
  ) async {
    final module =
        PresetVisPlugin.parse(
              "p",
              "amped-preset 1\nname: Bare\n[shape s]\npoints: 1\n",
            ).modules.single
            as VisTitledModule;
    var changes = 0;
    await show(tester, module, onChanged: () => changes++);
    expect(find.byType(CheckboxListTile), findsOneWidget);
    await tester.tap(find.text("Show song title"));
    await tester.pump();
    expect(module.showTitle, isTrue);
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isTrue,
    );
    expect(changes, 1);
  });

  testWidgets("each kind of control changes the preset's configuration", (
    tester,
  ) async {
    final plugin = PresetVisPlugin.parse(
      "p",
      "amped-preset 1\nname: All\n"
          'slider s "Slide" 0..10 = 5\n'
          'toggle t "Flip" = off\n'
          'choice c "Pick" "One" | "Two" = "One"\n'
          'color k "Tint" = #102030\n'
          "[shape s1]\npoints: 1\n",
    );
    await show(tester, plugin.modules.single);
    int saved(String key) => (plugin.saveConfig()! as Map)[key] as int;

    await tester.drag(find.byType(Slider), const Offset(400, 0));
    await tester.pump();
    expect(saved("s"), 10);

    await tester.tap(find.text("Flip"));
    await tester.pump();
    expect(saved("t"), 1);

    await tester.tap(find.text("One"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Two").last);
    await tester.pumpAndSettle();
    expect(saved("c"), 1);

    final swatch = find.descendant(
      of: find.ancestor(of: find.text("Tint"), matching: find.byType(Row)),
      matching: find.byType(InkWell),
    );
    await tester.tap(swatch.first);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Slider).at(1), const Offset(400, 0));
    await tester.tap(find.text("OK").last);
    await tester.pumpAndSettle();
    expect(saved("k"), 0xff2030);

    await tester.tap(find.text("Defaults"));
    await tester.pump();
    expect(saved("k"), 0x102030);
  });
}
