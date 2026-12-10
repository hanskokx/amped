import "dart:io";

import "package:amped/src/app/amped_shell.dart";
import "package:amped/src/features/preferences/screens/pages/vis_page.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_vis/amped_vis.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "vis_test_host.dart";

/// Only what the page's list asks of the app.
class _Shell implements AmpedShell {
  _Shell(this.vis);

  @override
  final TestVisHost vis;

  @override
  PlayerState get player => vis.player;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Lets file writes and what follows them happen.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }
}

/// The page alone, without the preview, which draws in an isolate of its own.
Future<VisHost> showPage(WidgetTester tester) async {
  final temp = Directory.systemTemp.createTempSync("amped_vis_page");
  addTearDown(() => temp.deleteSync(recursive: true));
  if (injector.isRegistered<KeyValueStore>()) {
    await injector.unregister<KeyValueStore>();
  }
  final store = MemoryKeyValueStore();
  injector.registerSingleton<KeyValueStore>(store);
  final vis = TestVisHost(
    PlayerState(engine: AudioEngine()),
    store: store,
    presets: PresetStore(folder: () async => Directory("${temp.path}/p")),
  );
  addTearDown(vis.dispose);
  await tester.runAsync(vis.load);
  tester.view
    ..physicalSize = const Size(660, 560)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: VisPage(shell: _Shell(vis), active: false)),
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
    await settle(tester);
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
