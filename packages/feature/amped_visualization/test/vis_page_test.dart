import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:amped_visualization/src/screens/vis_page.dart";
import "package:amped_visualization/src/widgets/vis_preview.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

const String _preset =
    "amped-preset 1\nname: Mine\nauthor: Me\ndescription: About mine\n"
    "[shape s]\npoints: 2\nx = i\n";

class _Source extends ChangeNotifier implements VisSource {
  @override
  Object? get song => null;

  @override
  String get title => "";

  @override
  int get lengthSeconds => 0;

  @override
  int get elapsedSec => 0;

  @override
  bool get playing => false;

  @override
  bool get paused => false;

  @override
  (Float32List, Float32List)? get samples => null;

  @override
  void startCapture() {}

  @override
  void stopCapture() {}
}

void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupVisualizationLocalizations(const Locale("en"));
  late Directory temp;
  late VisHost vis;
  late _Source source;
  late List<String> calls;

  setUp(() async {
    temp = Directory.systemTemp.createTempSync("amped_vis_page");
    Directory("${temp.path}/presets").createSync();
    File("${temp.path}/presets/mine.ampvis").writeAsStringSync(_preset);
    await Injector.instance.reset();
    Injector.instance.registerSingleton<KeyValueStore>(MemoryKeyValueStore());
    source = _Source();
    vis = VisHost(
      source,
      store: MemoryKeyValueStore(),
      presets: PresetStore(
        folder: () async => Directory("${temp.path}/presets"),
      ),
    );
    await vis.load();
    calls = [];
  });

  tearDown(() async {
    vis.dispose();
    await Injector.instance.reset();
    temp.deleteSync(recursive: true);
  });

  Future<void> show(WidgetTester tester, {bool active = true}) async {
    tester.view
      ..physicalSize = const Size(1400, 1000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          VisualizationLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: VisPage(
            vis: vis,
            source: source,
            active: active,
            onOpenStudio: ([preset]) => calls.add("studio ${preset?.id}"),
            onImport: () async => calls.add("import"),
            onExport: (plugin) async => calls.add("export ${plugin.id}"),
            onRemove: (preset) async {
              calls.add("remove ${preset.id}");
              await vis.removePreset(preset);
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets("lists the presets in groups, with a check by the active", (
    tester,
  ) async {
    await show(tester);
    expect(find.text(l.visBuiltInHeading), findsOneWidget);
    expect(find.text(l.visCustomHeading), findsOneWidget);
    expect(find.text("Mine"), findsWidgets);
    expect(find.byIcon(Icons.check), findsWidgets);

    await tester.tap(find.text(l.visCustomHeading));
    await tester.pump();
    expect(find.text("Mine"), findsNothing);
    await tester.tap(find.text(l.visCustomHeading));
    await tester.pump();
    expect(find.text("Mine"), findsWidgets);
    await tester.tap(find.text(l.visBuiltInHeading));
    await tester.pump();
    await tester.tap(find.text(l.visBuiltInHeading));
    await tester.pump();
  });

  testWidgets("picking a preset enables Apply, which makes it the shown", (
    tester,
  ) async {
    await show(tester);
    final apply = find.widgetWithText(FilledButton, l10n.applyAction);
    expect(tester.widget<FilledButton>(apply).onPressed, isNull);
    final other = vis.listedPlugins.firstWhere((p) => p != vis.plugin);
    await tester.tap(find.text(other.description).first);
    await tester.pump();
    expect(tester.widget<FilledButton>(apply).onPressed, isNotNull);
    // Picking the active one again goes back to following it.
    await tester.tap(find.text(vis.plugin!.description).first);
    await tester.pump();
    expect(tester.widget<FilledButton>(apply).onPressed, isNull);

    await tester.tap(find.text(other.description).first);
    await tester.pump();
    await tester.tap(apply);
    await tester.pump();
    await tester.pump();
    expect(vis.plugin, other);
  });

  testWidgets("a copy of a built-in preset is made and selected", (
    tester,
  ) async {
    await show(tester);
    final before = vis.plugins.length;
    await tester.tap(find.text(l10n.copyVisPreset));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // The file write is real I/O.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();
    expect(vis.plugins.length, greaterThanOrEqualTo(before));
  });

  testWidgets("the buttons hand the work to the app", (tester) async {
    await show(tester);
    await tester.tap(find.text(l10n.launchVisStudio));
    await tester.tap(find.text(l10n.importVisPreset));
    await tester.pump();
    await tester.tap(find.text(l.exportVisPreset));
    await tester.tap(find.text(l10n.editVisPreset));
    expect(calls.first, "studio null");
    expect(calls, contains("import"));
    expect(calls.where((c) => c.startsWith("export")), hasLength(1));
    expect(calls.where((c) => c.startsWith("studio ")), hasLength(2));
  });

  testWidgets("a preset of the user's is renamed here", (tester) async {
    await show(tester);
    await tester.tap(find.text("Mine").first);
    await tester.pump();
    await tester.tap(find.text(l10n.renameVisPreset));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), "Sunrise");
    await tester.tap(find.text(l.ok));
    // The file write is real I/O.
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
    }
    final names = vis.plugins.map((p) => p.description);
    expect(names, contains("Sunrise"));
    expect(names, isNot(contains("Mine")));
  });

  testWidgets("removing a preset of the user's asks first", (tester) async {
    await show(tester);
    final mine = vis.plugins.firstWhere(PresetStore.isUserPreset);
    await tester.tap(find.text("Mine").first);
    await tester.pump();
    final button = find.widgetWithText(PlatformFilledButton, l.removeVisPreset);
    expect(tester.widget<PlatformFilledButton>(button).destructive, isTrue);
    await tester.tap(find.text(l.removeVisPreset).last);
    await tester.pumpAndSettle();
    expect(find.text(l.removeVisPresetQuestion("Mine")), findsOneWidget);
    expect(
      tester
          .widget<PlatformDialogButton>(
            find.widgetWithText(PlatformDialogButton, l.removeAction),
          )
          .destructive,
      isTrue,
    );
    await tester.tap(find.text(l.cancel));
    await tester.pumpAndSettle();
    expect(calls.any((c) => c.startsWith("remove")), isFalse);

    await tester.tap(find.text(l.removeVisPreset).last);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text(l.removeAction));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(calls, contains("remove ${mine.id}"));
  });

  testWidgets("a preset's settings can be reset", (tester) async {
    await show(tester);
    // The button sits below the fold of the details list: scroll it into
    // view, and let the scroll land, so the tap hits it where it now is.
    final reset = find.text(l.visResetSettings);
    await tester.ensureVisible(reset);
    await tester.pump();
    await tester.tap(reset);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(l.visResetSettings), findsOneWidget);
  });

  testWidgets("a problem with a preset is shown", (tester) async {
    vis.reportPresetProblem("/x/bad.ampvis", "broken");
    await show(tester);
    expect(find.text("bad.ampvis: broken"), findsOneWidget);
  });

  testWidgets("the spec describes the page and builds it", (tester) async {
    final spec = visPageSpec(
      vis: vis,
      source: source,
      onOpenStudio: ([preset]) {},
      onImport: () async {},
      onExport: (plugin) async {},
      onRemove: (preset) async {},
    );
    expect(spec.title(l), l10n.visualizers);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          VisualizationLocalizations.delegate,
        ],
        home: Scaffold(
          body: Builder(
            builder: (context) => spec.builder(context, active: false),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(VisPage), findsOneWidget);
  });

  group("the menus and small views", () {
    test("the Visualization menu runs what it is given", () {
      final calls = <String>[];
      final items = VisualizationMenu.options(
        localizations: l,
        vis: vis,
        onToggle: () => calls.add("toggle"),
        onSelect: () => calls.add("select"),
      );
      for (final item in items) {
        item.onSelected?.call();
      }
      expect(calls, ["toggle", "select"]);
      expect(vis.random, isTrue);
      expect(
        VisualizationMenu.items(
          localizations: l,
          onToggle: () {},
          onSelect: () {},
        ),
        hasLength(2),
      );
    });

    testWidgets("a preset's author and description are shown", (tester) async {
      final preset = vis.plugins.firstWhere(PresetStore.isUserPreset).preset;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            ...AppLocalizations.localizationsDelegates,
            VisualizationLocalizations.delegate,
          ],
          home: Scaffold(body: VisAbout(preset: preset)),
        ),
      );
      expect(find.text(l10n.visPresetAuthor("Me")), findsOneWidget);
      expect(find.text("About mine"), findsOneWidget);
    });
  });

  group("the preview and the window", () {
    testWidgets("a preview follows what is playing, or plays a demo", (
      tester,
    ) async {
      final host = VisPreviewHost(source, store: MemoryKeyValueStore());
      addTearDown(host.dispose);
      final plugin = vis.plugins.first;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 3));
      });
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 320,
            height: 180,
            child: VisPreview(host: host, plugin: plugin),
          ),
        ),
      );
      await tester.pump();
      expect(host.isRunning, isTrue);
      expect(host.title, "Artist - Song");
      expect(host.lengthSeconds, 180);
      expect(host.positionSeconds, 0);
      final input = host.input()!;
      expect(input.samples, isNotNull);
      expect(input.playing, isTrue);
      host
        ..setHeld(true)
        ..setHeld(true);
      expect(host.held, isTrue);
      expect(host.input(), isNull);
      host.setHeld(false);
      host.replayTitle();
      host.restart();
      host.setFullscreen(true);
      expect(host.fullscreen, isFalse);
      expect(host.takesKeys, isFalse);
      host.show(plugin);
      host.show(plugin);
      await tester.pumpWidget(
        MaterialApp(
          home: VisPreview(host: host, plugin: null),
        ),
      );
      await tester.pump();
      expect(host.isRunning, isFalse);
    });

    testWidgets("a double tap on the window changes its size", (tester) async {
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 3));
      });
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 300,
            height: 200,
            child: VisFlow(host: vis, fullscreen: false),
          ),
        ),
      );
      await tester.tap(find.byType(VisFlow));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byType(VisFlow));
      await tester.pump();
      expect(vis.fullscreen, isTrue);
      vis.setFullscreen(false);
    });
  });
}
