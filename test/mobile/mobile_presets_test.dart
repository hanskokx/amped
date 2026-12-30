import "dart:async";
import "dart:io";

import "package:amped/src/mobile/mobile_menu_sheet.dart";
import "package:amped/src/mobile/mobile_opened_files.dart";
import "package:amped/src/mobile/mobile_presets.dart";
import "package:amped/src/mobile/mobile_services.dart";
import "package:amped/src/mobile/mobile_shell.dart";
import "package:amped/src/mobile/mobile_vis_page.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_vis/amped_vis.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

import "test_persistence.dart";

KeyValueStore settings = MemoryKeyValueStore();

class _Skins extends ChangeNotifier implements SkinManager {
  _Skins(this.current);

  @override
  final Skin current;

  @override
  SkinInfo get active => current.info;

  @override
  void followShades(bool Function(SkinWindow window) isShaded) =>
      current.followShades(isShaded);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Credentials implements RemoteCredentialStore {
  @override
  Future<RemoteLogin?> read(String server) async => null;
  @override
  Future<void> write(String server, RemoteLogin login) async {}
  @override
  Future<void> delete(String server) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel("amped/device");
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late Directory temp;
  late MobileShell shell;
  late MobilePresets presets;
  final l10n = lookupVisualizationLocalizations(const Locale("en"));
  final calls = <MethodCall>[];
  var opened = <String>[];
  String? shared;

  setUp(() async {
    if (Injector.instance.isRegistered<KeyValueStore>()) {
      await Injector.instance.unregister<KeyValueStore>();
    }
    Injector.instance.registerSingleton<KeyValueStore>(MemoryKeyValueStore());
    settings = MemoryKeyValueStore();
    temp = Directory.systemTemp.createTempSync("amped_mobile_presets");
    calls.clear();
    opened = [];
    shared = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == "takeOpenedFiles") return opened;
      if (call.method == "shareFile") {
        final path = (call.arguments as Map)["path"] as String;
        shared = File(path).readAsStringSync();
      }
      return null;
    });
    final phonePlayer = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: AudioEngine(),
    );
    MobileServices.register(
      player: phonePlayer,
      sources: LibrarySourceManager(
        store: settings,
        local: MediaLibrary(),
        credentials: _Credentials(),
      ),
    );
    shell = MobileShell(
      player: phonePlayer,
      skins: _Skins(
        ClassicSkin(const SkinInfo(name: "Base"), await loadBaseSkin()),
      ),
      localizations: await AppLocalizations.delegate.load(const Locale("en")),
      persistence: scratchPersistence(phonePlayer),
      presetStore: PresetStore(
        folder: () async => Directory("${temp.path}/presets"),
      ),
    );
    await shell.vis.load();
    presets = MobilePresets(shell, temporary: () async => temp);
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    temp.deleteSync(recursive: true);
  });

  /// A file as the system's side hands over what was opened.
  String openedFile(String name, String text) {
    final file = File("${temp.path}/$name")..writeAsStringSync(text);
    return file.path;
  }

  for (final extension in ["ampvis"]) {
    test("an opened .$extension file is added and shown", () async {
      final count = shell.vis.plugins.length;
      final path = openedFile(
        "mine.$extension",
        shell.vis.plugin!.preset.source,
      );
      opened = [path];
      await openFilesFromOutside(shell);
      expect(shell.vis.plugins, hasLength(count + 1));
      expect(PresetStore.isUserPreset(shell.vis.plugin!), isTrue);
      expect(shell.visOpen, isTrue);
      expect(File(path).existsSync(), isFalse, reason: "the copy is spent");
    });
  }

  test("an opened file that is no preset is turned down", () async {
    final count = shell.vis.plugins.length;
    final paths = [
      openedFile("photo.bin", "not a preset"),
      openedFile("broken.ampvis", "nor this"),
    ];
    opened = paths;
    await openFilesFromOutside(shell);
    expect(shell.vis.plugins, hasLength(count));
    expect(shell.visOpen, isFalse);
    expect(paths.where((path) => File(path).existsSync()), isEmpty);
  });

  test("an opened backup is restored, not added as a preset", () async {
    final count = shell.vis.plugins.length;
    final path = openedFile("all.ampcfg", "backup");
    opened = [path];
    final restored = <String>[];

    await openFilesFromOutside(
      shell,
      restore: (file) async => restored.add(File(file).readAsStringSync()),
    );

    expect(restored, ["backup"]);
    expect(shell.vis.plugins, hasLength(count));
    expect(File(path).existsSync(), isFalse);
  });

  test(
    "an opened playlist is imported and played from what it can reach",
    () async {
      shell.supportFolder = () async => temp.path;
      final path = openedFile(
        "Radio.pls",
        "[playlist]\nFile1=https://example.com/one\nTitle1=One\n"
            "File2=beside-the-list.mp3\nFile3=https://example.com/two\n",
      );
      opened = [path];
      await openFilesFromOutside(shell);
      expect(shell.player.playlist.entries.map((entry) => entry.location), [
        "https://example.com/one",
        "https://example.com/two",
      ]);
      expect(shell.player.plOpen, isTrue);
      // A title with no length, as stations have, is kept.
      expect(shell.player.playlist.entries.first.title, "One");
      expect(shell.savedPlaylists.playlists.single.name, "Radio");
      expect(File(path).existsSync(), isFalse);
    },
  );

  test("an opened playlist with nothing to reach changes nothing", () async {
    await shell.player.playlist.add(["https://example.com/kept"]);
    final path = openedFile("elsewhere.m3u", "one.mp3\ntwo.mp3\n");
    opened = [path];
    await openFilesFromOutside(shell);
    expect(
      shell.player.playlist.entries.single.location,
      "https://example.com/kept",
    );
    expect(shell.savedPlaylists.playlists, isEmpty);
    expect(File(path).existsSync(), isFalse);
  });

  test("sharing hands over the preset's own text", () async {
    final plugin = shell.vis.plugins.first;
    await presets.share(plugin);
    expect(shared, plugin.preset.source);
    expect(calls.single.method, "shareFile");
    expect((calls.single.arguments as Map)["path"], endsWith(".ampvis"));
  });

  group("importing a picked file", () {
    const picker = MethodChannel("plugins.flutter.io/file_selector");
    String? picked;

    setUp(() {
      picked = null;
      messenger.setMockMethodCallHandler(
        picker,
        (call) async => picked == null ? null : [picked],
      );
    });

    tearDown(() => messenger.setMockMethodCallHandler(picker, null));

    Future<void> import() async {
      unawaited(presets.import());
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 40));
      }
    }

    test("nothing picked adds nothing", () async {
      final before = shell.vis.plugins.length;
      await import();
      expect(shell.vis.plugins.length, before);
    });

    test("a file that is no preset is turned down", () async {
      picked = openedFile("notes.txt", "hello");
      final before = shell.vis.plugins.length;
      await import();
      expect(shell.vis.plugins.length, before);
    });
  });

  test("a picked preset keeps its name, even as Android hands it over", () {
    expect(MobilePresets.pickedName("a.AMPVIS"), "a.AMPVIS");
    expect(MobilePresets.pickedName("a.bin"), "a.ampvis");
    expect(MobilePresets.pickedName("a.wsz"), isNull);
  });

  test("the options are Fullscreen, Random, import and the list", () {
    final text = shell.localizations;
    final labels = [
      for (final item in shell.visualizer.options())
        if (!item.separator) item.label,
    ];
    final actions = [
      text.fullscreen,
      text.random,
      text.mobileImportVisPreset,
    ];
    expect(labels, [
      ...actions,
      for (final plugin in shell.vis.listedPlugins) plugin.description,
    ]);
    expect(shell.visualizer.optionIcons.keys, actions);
  });

  testWidgets("the list shows who made each, what it is, and a cog", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final text = shell.localizations;
    final source = shell.vis.plugins.first.preset.source;
    PresetVisPlugin added(String id, String about) => PresetVisPlugin.parse(
      "preset.user.$id",
      source
          .replaceFirst(RegExp(r"^name:.*$", multiLine: true), "name: $id")
          .replaceAll(
            RegExp(r"^(author|description):.*\n", multiLine: true),
            "",
          )
          .replaceFirst("name: $id\n", "name: $id\n$about"),
    );
    shell.vis.plugins
      ..clear()
      ..addAll([
        added("told", "author: Someone\ndescription: Does a thing.\n"),
        added("untold", ""),
      ]);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: shell.navigatorKey,
        scaffoldMessengerKey: shell.messengerKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(),
      ),
    );
    unawaited(shell.visualizer.showOptions());
    await tester.pumpAndSettle();

    Finder row(String name) => find.widgetWithText(ListTile, name);
    await tester.scrollUntilVisible(
      row("untold"),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    Finder within(String name, Finder what) =>
        find.descendant(of: row(name), matching: what);
    expect(within("told", find.text("Someone")), findsOneWidget);
    expect(within("told", find.text("Does a thing.")), findsOneWidget);
    expect(tester.widget<ListTile>(row("untold")).subtitle, isNull);
    for (final name in ["told", "untold"]) {
      expect(within(name, find.byType(VerticalDivider)), findsOneWidget);
      expect(
        tester.getCenter(within(name, find.byType(VerticalDivider))).dx,
        lessThan(
          tester.getCenter(within(name, find.byIcon(Icons.settings))).dx,
        ),
      );
    }

    // Only the user's own can be shared from the list: these are.
    for (final name in ["told", "untold"]) {
      expect(find.byTooltip(text.visShareNamed(name)), findsOneWidget);
    }

    // The cog opens the page without selecting, and the list stays.
    final selected = shell.vis.plugin;
    await tester.tap(find.byTooltip(text.visSettingsFor("untold")));
    await tester.pumpAndSettle();
    expect(find.byType(VisAbout), findsOneWidget);
    expect(find.byType(VisSettings), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(shell.vis.plugin, same(selected));

    // The rest of the row selects, and closes the list.
    await tester.tap(row("untold"));
    await tester.pumpAndSettle();
    expect(shell.vis.plugin!.description, "untold");
    expect(row("untold"), findsNothing);
  });

  for (final (way, close) in <(String, Future<void> Function(WidgetTester))>[
    (
      "dragged down",
      (tester) => tester.fling(
        find.byKey(const ValueKey("menu-drag-handle")),
        const Offset(0, 500),
        2000,
      ),
    ),
    (
      "tapped",
      (tester) => tester.tap(find.byKey(const ValueKey("menu-drag-handle"))),
    ),
  ]) {
    testWidgets("a menu that fills the screen closes when its handle is $way", (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: shell.navigatorKey,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(),
        ),
      );
      unawaited(shell.visualizer.showOptions());
      await tester.pumpAndSettle();
      expect(find.byType(ListTile), findsWidgets);
      expect(tester.getSize(find.byType(BottomSheet)).height, 850);
      await close(tester);
      await tester.pumpAndSettle();
      expect(find.byType(ListTile), findsNothing);
    });
  }

  test("built-in visualizers come first, then the user's, each by name", () {
    final text = shell.localizations;
    final source = shell.vis.plugins.first.preset.source;
    List<String> names(List<TouchMenuSection> sections) => [
      for (final section in sections)
        for (final item in section.items) item.label,
    ];
    final alone = <TouchMenuSection>[];
    final listed = shell.visualizer.options(sections: alone);
    expect(alone, isEmpty, reason: "no categories with built-ins alone");
    final builtIn = [for (final plugin in shell.vis.plugins) plugin.description]
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    expect(listed.map((item) => item.label).where(builtIn.contains), builtIn);

    // The user's sort among themselves, numbers by value, whatever the case.
    for (final name in ["Wave 10", "wave 2", "Aardvark"]) {
      shell.vis.plugins.add(
        PresetVisPlugin.parse(
          "preset.user.$name",
          source.replaceFirst(
            RegExp(r"^name:.*$", multiLine: true),
            "name: $name",
          ),
        ),
      );
    }
    final sections = <TouchMenuSection>[];
    final all = shell.visualizer.options(sections: sections);
    expect(sections.map((section) => section.title), [
      text.visBuiltInHeading,
      text.visCustomHeading,
    ]);
    expect(names(sections), [...builtIn, "Aardvark", "wave 2", "Wave 10"]);
    expect(
      all.map((item) => item.label).skip(all.length - names(sections).length),
      names(sections),
    );
  });

  testWidgets("categories fold, and stay folded", (tester) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final text = shell.localizations;
    final first = shell.vis.plugins.first;
    final name = first.description;
    shell.vis.plugins.add(
      PresetVisPlugin.parse(
        "preset.user.mine",
        first.preset.source.replaceFirst(
          RegExp(r"^name:.*$", multiLine: true),
          "name: Mine",
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: shell.navigatorKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(),
      ),
    );
    Future<void> open() async {
      unawaited(shell.visualizer.showOptions());
      await tester.pumpAndSettle();
    }

    Finder row(String label) => find.widgetWithText(ListTile, label);
    await open();
    expect(row(name), findsOneWidget);
    expect(row("Mine"), findsOneWidget);

    await tester.tap(find.text(text.visBuiltInHeading));
    await tester.pumpAndSettle();
    expect(row(name), findsNothing);
    expect(row("Mine"), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey("menu-drag-handle")));
    await tester.pumpAndSettle();
    await open();
    expect(row(name), findsNothing, reason: "still folded");
    await tester.tap(find.text(text.visBuiltInHeading));
    await tester.pumpAndSettle();
    expect(row(name), findsOneWidget);
  });

  test("a built-in visualizer's entry has no share button", () {
    final details = <NativeMenuItem, TouchMenuDetail>{};
    shell.visualizer.options(details: details);
    expect(details, hasLength(shell.vis.plugins.length));
    expect(details.values.map((detail) => detail.share), everyElement(isNull));
    // And every one says Amped made it, or who did.
    expect(
      details.values.map((detail) => detail.chip),
      everyElement(isNotNull),
    );
  });

  testWidgets("only an added visualizer can be removed, once confirmed", (
    tester,
  ) async {
    final text = shell.localizations;
    final builtIn = shell.vis.plugins.first;
    late PresetVisPlugin mine, after;
    await tester.runAsync(() async {
      // Next after it in the list, and before it among the added ones.
      for (final name in ["Zed", "Mine"]) {
        final file = openedFile(
          "${name.toLowerCase()}.ampvis",
          builtIn.preset.source.replaceFirst(
            RegExp(r"^name:.*$", multiLine: true),
            "name: $name",
          ),
        );
        await shell.vis.addPreset(file);
        if (name == "Zed") after = shell.vis.plugin!;
      }
      mine = shell.vis.plugin!;
    });
    final copy = File("${temp.path}/presets/mine.ampvis");
    expect(copy.existsSync(), isTrue);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: shell.navigatorKey,
        scaffoldMessengerKey: shell.messengerKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(),
      ),
    );

    unawaited(showVisPage(shell, builtIn));
    await tester.pumpAndSettle();
    expect(find.text(text.removeVisPreset), findsNothing);
    shell.navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();

    shell.vis
      ..start()
      ..setFullscreen(true);
    addTearDown(shell.vis.stop);

    // From the list, which stays open behind the page.
    unawaited(shell.visualizer.showOptions());
    await tester.pumpAndSettle();
    unawaited(showVisPage(shell, mine));
    await tester.pumpAndSettle();
    final remove = find.text(text.removeVisPreset);
    await tester.scrollUntilVisible(remove, 100);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(
      find.text(text.removeVisPresetQuestion("Mine")),
      findsOneWidget,
    );
    await tester.tap(find.text(text.cancel));
    await tester.pumpAndSettle();
    expect(shell.vis.plugins, contains(mine));
    expect(copy.existsSync(), isTrue);

    await tester.tap(remove);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text.removeAction));
    // The file is deleted in real time, and what follows runs in the test's.
    for (
      var i = 0;
      i < 50 && find.byType(MobileVisPage).evaluate().isNotEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(shell.vis.plugins, isNot(contains(mine)));
    expect(copy.existsSync(), isFalse);
    expect(find.byType(MobileVisPage), findsNothing);
    // The next in the list took its place, without stopping.
    expect(shell.vis.plugin, same(after));
    expect(shell.vis.isRunning, isTrue);
    expect(shell.vis.fullscreen, isTrue);
    // The list is still there, without it.
    expect(find.byType(BottomSheet), findsOneWidget);
    final list = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.widgetWithText(ListTile, "Zed"),
      200,
      scrollable: list,
    );
    expect(find.widgetWithText(ListTile, "Mine"), findsNothing);
    shell.vis.stop();
    // A stopped visualization's worker is given a moment to leave.
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets("settings are saved as they change, and can be reset", (
    tester,
  ) async {
    final text = shell.localizations;
    final plugin = shell.vis.plugins.first;
    final module = plugin.modules.single as VisTitledModule;
    final before = module.showTitle;
    Future<String?> saved() async => Injector.instance<KeyValueStore>()
        .getString("amped.vis_config.${plugin.id}");
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: shell.navigatorKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(),
      ),
    );
    unawaited(showVisPage(shell, plugin));
    await tester.pumpAndSettle();

    await tester.tap(find.text(l10n.visShowSongTitle));
    await tester.pump(MobileVisPage.settle);
    expect(await saved(), contains('"@title":${!before}'));

    await tester.scrollUntilVisible(find.text(text.visResetSettings), 100);
    await tester.tap(find.text(text.visResetSettings));
    await tester.pump(MobileVisPage.settle);
    expect(module.showTitle, before);
    expect(await saved(), contains('"@title":$before'));

    // Left at once, the last change is still saved.
    await tester.scrollUntilVisible(find.text(l10n.visShowSongTitle), -100);
    // A long page builds the row before it is on the screen.
    await tester.ensureVisible(find.text(l10n.visShowSongTitle));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.visShowSongTitle));
    await tester.pump();
    shell.navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(await saved(), contains('"@title":${!before}'));
  });
}
