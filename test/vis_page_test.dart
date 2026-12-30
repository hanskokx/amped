import "dart:io";

import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_vis_source.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_vis/amped_vis.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "vis_test_host.dart";

/// Lets file writes and what follows them happen.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }
}

/// Like [settle], but keeps going until [done] holds, so a slow disk cannot
/// make a test look at the page before the file write it waits on is over.
Future<void> settleUntil(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }
  await settle(tester);
}

/// The page alone, without the preview, which draws in an isolate of its own.
Future<VisHost> showPage(WidgetTester tester) async {
  final temp = Directory.systemTemp.createTempSync("amped_vis_page");
  addTearDown(() => temp.deleteSync(recursive: true));
  if (Injector.instance.isRegistered<KeyValueStore>()) {
    await Injector.instance.unregister<KeyValueStore>();
  }
  final store = MemoryKeyValueStore();
  Injector.instance.registerSingleton<KeyValueStore>(store);
  final vis = TestVisHost(
    PlayerAssembly.create(store: MemoryKeyValueStore(), engine: AudioEngine()),
    store: store,
    presets: PresetStore(folder: () async => Directory("${temp.path}/p")),
  );
  addTearDown(vis.dispose);
  await tester.runAsync(vis.load);
  tester.view
    ..physicalSize = const Size(660, 760)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => visPageSpec(
            vis: vis,
            source: PlayerVisSource(vis.player),
            onOpenStudio: ([preset]) {},
            onImport: () async {},
            onExport: (_) async {},
            onRemove: (_) async {},
          ).builder(context, active: false),
        ),
      ),
    ),
  );
  return vis;
}

Finder listed(String name) => find.widgetWithText(ListTile, name);

/// The preset in the list with the check mark.
Finder checked(String name) =>
    find.descendant(of: listed(name), matching: find.byIcon(Icons.check));

bool canApply(WidgetTester tester) =>
    tester
        .widget<ButtonStyleButton>(
          find.ancestor(
            of: find.text("Apply"),
            matching: find.bySubtype<ButtonStyleButton>(),
          ),
        )
        .onPressed !=
    null;

void main() {
  testWidgets("the page opens with the Visualizers header", (tester) async {
    await showPage(tester);

    final l10n = lookupVisualizationLocalizations(const Locale("en"));
    final header = tester.widget<PreferencesPageHeader>(
      find.byType(PreferencesPageHeader),
    );
    expect(header.icon, Icons.graphic_eq);
    expect(header.text, l10n.visualizers);
    // The header is above everything else, the studio button beside it.
    expect(find.text(l10n.launchVisStudio), findsOneWidget);
    await settle(tester);
  });

  testWidgets("selecting only previews, until Apply", (tester) async {
    final vis = await showPage(tester);
    final first = vis.plugins.first;
    final other = vis.plugins[1];
    expect(checked(first.description), findsOneWidget);
    expect(canApply(tester), isFalse);

    await tester.ensureVisible(listed(other.description));
    await tester.pumpAndSettle();
    await tester.tap(listed(other.description));
    await tester.pumpAndSettle();
    expect(vis.plugin, same(first));
    expect(checked(other.description), findsNothing);
    expect(canApply(tester), isTrue);

    await tester.tap(find.text("Apply"));
    await settle(tester);
    expect(vis.plugin, same(other));
    expect(checked(other.description), findsOneWidget);
    expect(canApply(tester), isFalse);

    // The check mark follows what else changes the visualization, as Next
    // and Random do.
    vis.next();
    await tester.pumpAndSettle();
    expect(checked(vis.plugin!.description), findsOneWidget);
    expect(checked(other.description), findsNothing);
    expect(canApply(tester), isFalse);
  });

  testWidgets("a changed setting is saved only by Apply", (tester) async {
    final vis = await showPage(tester);
    final plugin = vis.plugins.first;
    final module = plugin.modules.single as VisTitledModule;
    final before = module.showTitle;
    final toggle = find.widgetWithText(CheckboxListTile, "Show song title");

    Future<void> flip() async {
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pump(const Duration(milliseconds: 200));
    }

    await flip();
    expect(module.showTitle, before);
    expect(canApply(tester), isTrue);
    // Put back as it was, there is nothing to apply.
    await flip();
    expect(canApply(tester), isFalse);

    await flip();
    // Random moving on leaves the preset being set up in view.
    vis.next();
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(toggle).value, !before);

    await tester.tap(find.text("Apply"));
    await settle(tester);
    expect(module.showTitle, !before);
    expect(vis.plugin, same(plugin));
    expect(canApply(tester), isFalse);
  });

  testWidgets("custom presets bring headings that close their groups", (
    tester,
  ) async {
    final vis = await showPage(tester);
    expect(find.text("Built-in"), findsNothing);
    expect(find.text("Custom"), findsNothing);

    final builtIn = vis.plugins.first.description;
    await tester.runAsync(() => vis.copyPreset(vis.plugins.first, "Mine"));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text("Custom"));
    await tester.tap(find.text("Custom"));
    await tester.pump();
    expect(listed("Mine"), findsNothing);
    expect(listed(builtIn), findsOneWidget);

    // A new copy opens the group it is in.
    await tester.tap(find.text("Copy"));
    await settleUntil(
      tester,
      () => listed("$builtIn copy").evaluate().isNotEmpty,
    );
    expect(listed("Mine"), findsOneWidget);
    expect(listed("$builtIn copy"), findsOneWidget);

    await tester.ensureVisible(find.text("Built-in"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Built-in"));
    await tester.pump();
    expect(listed(builtIn), findsNothing);

    // With the last custom one gone, the built-ins show with no heading.
    for (final preset in vis.plugins.where(PresetStore.isUserPreset).toList()) {
      await tester.runAsync(() => vis.removePreset(preset));
    }
    await tester.pumpAndSettle();
    expect(find.text("Built-in"), findsNothing);
    expect(listed(builtIn), findsOneWidget);
  });
}
