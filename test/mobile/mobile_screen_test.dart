import "dart:async";

import "package:amped/src/mobile/mobile_app.dart";
import "package:amped/src/mobile/mobile_backdrop.dart";
import "package:amped/src/mobile/mobile_player_screen.dart";
import "package:amped/src/mobile/mobile_services.dart";
import "package:amped/src/mobile/mobile_shell.dart";
import "package:amped/src/mobile/mobile_window_stack_view.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/window_layout_state.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "test_persistence.dart";

KeyValueStore settings = MemoryKeyValueStore();

class _Skins extends ChangeNotifier implements SkinManager {
  _Skins(this.current);

  @override
  Skin current;

  void show(Skin skin) {
    current = skin;
    notifyListeners();
  }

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
  late MobileShell shell;
  late AppLocalizations text;

  setUp(() async {
    if (Injector.instance.isRegistered<KeyValueStore>()) {
      await Injector.instance.unregister<KeyValueStore>();
    }
    Injector.instance.registerSingleton<KeyValueStore>(MemoryKeyValueStore());
    settings = MemoryKeyValueStore();
    text = await AppLocalizations.delegate.load(const Locale("en"));
    final phonePlayer = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: AudioEngine(),
      layout: const WindowLayoutState(
        eqOpen: true,
        plOpen: true,
      ),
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
      localizations: text,
      persistence: scratchPersistence(phonePlayer),
    );
  });

  Future<void> pump(
    WidgetTester tester, {
    Size screen = const Size(400, 850),
  }) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: shell.navigatorKey,
        scaffoldMessengerKey: shell.messengerKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MobilePlayerScreen(shell: shell),
      ),
    );
    await tester.pump();
  }

  final menu = find.byKey(const ValueKey("main-menu"));

  testWidgets(
    "pages and dialogs are in the platform's look, the skinned "
    "player in the app's",
    (tester) async {
      tester.view.physicalSize = const Size(400, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final look = PlatformLook.forPlatform(defaultTargetPlatform);
      await tester.pumpWidget(AmpedMobileApp(shell: shell));
      await tester.pumpAndSettle();

      expect(
        PlatformLookScope.of(
          tester.element(find.byType(MobileWindowStackView)),
        ),
        PlatformLook.amped,
      );
      final over = shell.navigatorKey.currentContext!;
      expect(PlatformLookScope.of(over), look);
      expect(
        Theme.of(over).dialogTheme.constraints?.maxWidth,
        MobileWidthLimits.maxDialogWidth,
      );

      unawaited(
        shell.pushPage((_) => const PlatformScaffold(body: Text("a page"))),
      );
      await tester.pumpAndSettle();
      expect(PlatformLookScope.of(tester.element(find.text("a page"))), look);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );

  testWidgets("under Match skin the app is tinted by the skin's colors", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final base = shell.skins.current.classicData;
    final skins = shell.skins as _Skins
      ..show(ClassicSkin(const SkinInfo(name: baseSkinName), base));
    final appearance = Injector.instance<AppearanceService>()
      ..setTint(AmpedTint.skin);
    await tester.pumpWidget(AmpedMobileApp(shell: shell));
    await tester.pumpAndSettle();

    ThemeData shown() =>
        Theme.of(tester.element(find.byType(MobileWindowStackView)));
    expect(appearance.color, AmpedColors.accent);

    // A skin with white text and a gray selection color takes its artwork's
    // accent.
    const gray = PlEditConfig(
      normal: Color(0xFFFFFFFF),
      normalBg: Color(0x00000000),
      selectedBg: Color(0xFF808080),
    );
    const artwork = Color(0xFF3060C0);
    skins.show(
      ClassicSkin(
        const SkinInfo(name: "Gray"),
        base.copyWith(pledit: gray, artworkAccent: artwork),
      ),
    );
    await tester.pumpAndSettle();

    expect(appearance.color, artwork);
    expect(
      shown().colorScheme.primary,
      AmpedPalette.tinted(shown().brightness, artwork).accentSoft,
    );
    // The pages and dialogs take the tint too.
    expect(
      Theme.of(shell.navigatorKey.currentContext!).colorScheme.primary,
      AmpedPalette.tinted(shown().brightness, artwork).accent,
    );

    // Text with a color of its own wins over the artwork.
    const text = Color(0xFF00A0E8);
    skins.show(
      ClassicSkin(
        const SkinInfo(name: "Blue"),
        base.copyWith(
          pledit: const PlEditConfig(normal: text),
          artworkAccent: artwork,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(appearance.color, text);
  });

  testWidgets("closing or shading the playlist opens no visualizer", (
    tester,
  ) async {
    await pump(tester);
    shell.toggleShade(SkinWindow.pl);
    await tester.pump();
    expect(find.byType(VisWindow), findsNothing);
    shell
      ..setOpen(SkinWindow.pl, false)
      ..setOpen(SkinWindow.eq, false);
    await tester.pump();
    expect(find.byType(VisWindow), findsNothing);
  });

  testWidgets("the menu opens the visualizer under the other windows", (
    tester,
  ) async {
    await pump(tester);
    Rect rect(Type type) => tester.getRect(find.byType(type));
    final alone = rect(PlWindow);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text.visualizerTitle));
    await tester.pumpAndSettle();
    expect(shell.visOpen, isTrue);
    // The playlist stays as tall, and the screen scrolls to what opened.
    expect(rect(PlWindow).height, alone.height);
    expect(rect(VisWindow).top, rect(PlWindow).bottom);
    expect(rect(PlWindow).top, lessThan(alone.top));
    expect(rect(VisWindow).bottom, moreOrLessEquals(850, epsilon: 1));

    shell.setOpen(SkinWindow.vis, false);
    await tester.pumpAndSettle();
    expect(find.byType(VisWindow), findsNothing);
    expect(rect(PlWindow), alone);
    expect(tester.takeException(), isNull);
  });

  testWidgets("the visualizer's close button closes it", (tester) async {
    shell.setVisOpen(true);
    await pump(tester);
    await tester.ensureVisible(find.byType(VisWindow));
    await tester.pumpAndSettle();
    // Where the frame has its close button.
    final window = tester.getRect(find.byType(VisWindow));
    final scale = window.width / 275;
    await tester.tapAt(window.topLeft + const Offset(268, 7) * scale);
    await tester.pump(const Duration(milliseconds: 400));
    expect(shell.visOpen, isFalse);
    expect(find.byType(VisWindow), findsNothing);
  });

  test("an opened visualizer stays open the next time", () async {
    shell.setVisOpen(true);
    await Future<void>.delayed(Duration.zero);
    expect(
      Injector.instance<KeyValueStore>().getBool("amped.mobile_vis_open"),
      isTrue,
    );
    await shell.loadVisOpen();
    expect(shell.visOpen, isTrue);
  });

  testWidgets("a double tap on a title bar shades the window", (tester) async {
    await pump(tester);
    for (final window in [SkinWindow.main, SkinWindow.eq, SkinWindow.pl]) {
      final title = find.byKey(ValueKey("title-${window.name}"));
      await tester.tap(title);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(title);
      await tester.pumpAndSettle();
      expect(shell.baseSize(window).height, SkinWindow.shadeHeight);
    }
  });

  testWidgets("Back unpicks the playlist's selection, taps elsewhere don't", (
    tester,
  ) async {
    await tester.runAsync(
      () => shell.player.playlist.add(["http://a.example/"]),
    );
    await pump(tester);
    shell.player.playlist.select({0});
    await tester.pump();
    // Beside the equalizer's controls, and below the playlist's one track.
    await tester.tapAt(
      tester.getTopLeft(find.byType(EqWindow)) + const Offset(200, 40),
    );
    await tester.tapAt(tester.getCenter(find.byType(PlWindow)));
    await tester.pump(const Duration(milliseconds: 400));
    expect(shell.player.playlist.selected, {0});

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pump();
    expect(shell.player.playlist.selected, isEmpty);
    expect(find.byType(MainWindowView), findsOneWidget);
  });

  testWidgets("the main window has nothing that closes it", (tester) async {
    await pump(tester);
    expect(find.byKey(const ValueKey("hidden-minimize")), findsOneWidget);
    expect(find.byKey(const ValueKey("hidden-close")), findsOneWidget);
    // Where the skin draws its close button.
    final window = tester.getRect(find.byType(MainWindowView));
    final scale = window.width / 275;
    await tester.tapAt(window.topLeft + const Offset(268, 7) * scale);
    await tester.pumpAndSettle();
    expect(find.byType(MainWindowView), findsOneWidget);
    shell
      ..closeMainWindow()
      ..setOpen(SkinWindow.main, false);
    await tester.pumpAndSettle();
    expect(find.byType(MainWindowView), findsOneWidget);
  });

  testWidgets("a wide screen puts the playlist beside the other two", (
    tester,
  ) async {
    await pump(tester, screen: const Size(850, 390));
    Rect rect(Type type) => tester.getRect(find.byType(type));
    expect(rect(PlWindow).left, rect(MainWindowView).right);
    expect(rect(PlWindow).top, rect(MainWindowView).top);
    expect(rect(EqWindow).top, rect(MainWindowView).bottom);
    expect(find.byType(VisWindow), findsNothing);

    // With no room under the playlist, the visualizer starts a column.
    shell.setVisOpen(true);
    await tester.pumpAndSettle();
    expect(
      rect(VisWindow).left,
      moreOrLessEquals(rect(PlWindow).right, epsilon: 0.01),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets("turning the screen keeps the playlist as it was", (
    tester,
  ) async {
    await pump(tester);
    final before = tester.element(find.byType(PlWindow));
    tester.view.physicalSize = const Size(850, 400);
    await tester.pump();
    expect(tester.element(find.byType(PlWindow)), same(before));
    expect(tester.takeException(), isNull);
  });

  testWidgets("a tablet's windows leave room around them for the gradient", (
    tester,
  ) async {
    for (final screen in const [Size(820, 1180), Size(1180, 820)]) {
      await pump(tester, screen: screen);
      final landscape = screen.width > screen.height;
      final main = tester.getRect(find.byType(MainWindowView));
      final playlist = tester.getRect(find.byType(PlWindow));
      // Two columns, no larger than double size.
      expect(main.width, landscape ? 550 : screen.width / 2);
      expect(playlist.left, moreOrLessEquals(main.right, epsilon: 0.01));
      final windows = main.expandToInclude(playlist);
      expect(
        windows.height,
        moreOrLessEquals((landscape ? 232 : 464) * main.width / 275),
      );
      // In the middle.
      expect(windows.center.dx, moreOrLessEquals(screen.width / 2));
      expect(find.byType(IconGradient), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets("a finger beside the small menu button opens the menu", (
    tester,
  ) async {
    await pump(tester);
    // Near the far corner of the area's top, well outside the 9x9 picture.
    final corner = tester.getRect(menu).topRight + const Offset(-3, 3);
    await tester.tapAt(corner);
    await tester.pumpAndSettle();
    expect(find.text(text.aboutAmpedTitle), findsOneWidget);
  });

  testWidgets("the menu opens and closes the Media Library's window", (
    tester,
  ) async {
    await pump(tester);
    Future<void> choose() async {
      await tester.ensureVisible(find.byType(MainWindowView));
      await tester.pumpAndSettle();
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.text(text.mediaLibrary).last);
      await tester.pumpAndSettle();
    }

    await choose();
    expect(find.byType(LibraryWindow), findsOneWidget);
    expect(find.text(text.mobileAddMediaSource), findsOneWidget);
    // In the stack, not over the player.
    expect(find.byType(MainWindowView), findsOneWidget);

    // The skin's frame closes it.
    await tester.ensureVisible(find.byType(LibraryWindow));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey("library-close")));
    await tester.pumpAndSettle();
    expect(find.byType(LibraryWindow), findsNothing);

    await choose();
    expect(find.byType(MainWindowView), findsOneWidget);

    await choose();
    expect(find.byType(LibraryWindow), findsNothing);
    expect(find.text(text.mobileAddMediaSource), findsNothing);
  });

  testWidgets("skins and windows are reached from the main menu only", (
    tester,
  ) async {
    await pump(tester);
    shell.showPreferences();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(text.crossfade),
      500,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text(text.crossfade), findsOneWidget);
    expect(find.text(text.skins), findsNothing);
    expect(find.text(text.equalizer), findsNothing);
    expect(find.text(text.playlistEditor), findsNothing);
  });

  testWidgets("every entry of the main menu has an icon", (tester) async {
    await pump(tester);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    final entries = tester.widgetList<ListTile>(find.byType(ListTile)).toList();
    expect(entries, isNotEmpty);
    for (final entry in entries) {
      final label = (entry.title! as Text).data!;
      expect((entry.leading! as PlatformGlyph).icon, shell.menuIcons[label]);
    }
    // The open equalizer and playlist are ticked, past their icons.
    expect(find.byIcon(Icons.check), findsNWidgets(2));
  });

  testWidgets("the main menu's pages end in a chevron", (tester) async {
    await pump(tester);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    final chevrons = [
      for (final entry in tester.widgetList<ListTile>(find.byType(ListTile)))
        if (entry.trailing case PlatformGlyph(icon: Icons.chevron_right))
          (entry.title! as Text).data,
    ];
    expect(chevrons, [text.bookmarks, text.skins, text.preferences]);
  });

  testWidgets("windows are cut to the shape the skin gives them", (
    tester,
  ) async {
    final base = await tester.runAsync(loadBaseSkin);
    // The top half of the main window, then only its left end when shaded.
    final regions = parseRegions("""
[Normal]
NumPoints=4
PointList=0,0, 275,0, 275,58, 0,58
[WindowShade]
NumPoints=4
PointList=0,0, 100,0, 100,14, 0,14
""");
    final data = ClassicSkinData(
      name: "Shaped",
      images: base!.images,
      regions: regions,
      regionPaths: {for (final e in regions.entries) e.key: e.value.toPath()!},
    );
    final phonePlayer = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: AudioEngine(),
      layout: const WindowLayoutState(
        eqOpen: true,
        plOpen: true,
      ),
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
      skins: _Skins(ClassicSkin(const SkinInfo(name: "Shaped"), data)),
      localizations: text,
      persistence: scratchPersistence(phonePlayer),
    );
    await pump(tester);

    /// Whether a finger at [point], in skin pixels, lands on the main window.
    bool drawn(Offset point) {
      final window = tester.getRect(find.byType(MainWindowView));
      final at = window.topLeft + point * (window.width / 275);
      final target = tester.renderObject(find.byType(MainWindowView));
      return tester
          .hitTestOnBinding(at)
          .path
          .any((entry) => entry.target == target);
    }

    expect(drawn(const Offset(40, 30)), isTrue);
    expect(drawn(const Offset(40, 90)), isFalse);

    shell.toggleShade(SkinWindow.main);
    await tester.pump();
    expect(drawn(const Offset(50, 7)), isTrue);
    expect(drawn(const Offset(200, 7)), isFalse);
  });
}
