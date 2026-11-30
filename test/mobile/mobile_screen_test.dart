import "package:amped/src/library/library_source_manager.dart";
import "package:amped/src/library/media_library.dart";
import "package:amped/src/mobile/mobile_backdrop.dart";
import "package:amped/src/mobile/mobile_player_screen.dart";
import "package:amped/src/mobile/mobile_shell.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped/src/remote/remote_credentials.dart";
import "package:amped/src/skin/skin_manager.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_skin/amped_skin.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences/shared_preferences.dart";

class _Skins extends ChangeNotifier implements SkinManager {
  _Skins(this.current);

  @override
  final Skin current;

  @override
  SkinInfo get active => current.info;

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
    SharedPreferences.setMockInitialValues({});
    text = await AppLocalizations.delegate.load(const Locale("en"));
    shell = MobileShell(
      player: PlayerState(engine: AudioEngine(), eqOpen: true, plOpen: true),
      skins: _Skins(
        ClassicSkin(const SkinInfo(name: "Base"), await loadBaseSkin()),
      ),
      localizations: text,
      sources: LibrarySourceManager(
        local: MediaLibrary(),
        credentials: _Credentials(),
      ),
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

  testWidgets("the menu opens the visualizer, which shares the free room", (
    tester,
  ) async {
    await pump(tester);
    Rect rect(Type type) => tester.getRect(find.byType(type));
    final alone = rect(PlWindow).height;
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text.visualizerTitle));
    await tester.pumpAndSettle();
    expect(shell.visOpen, isTrue);
    // The playlist makes room for it.
    expect(rect(VisWindow).top, rect(PlWindow).bottom);
    expect(rect(PlWindow).height, lessThan(alone));
    expect(
      rect(PlWindow).height + rect(VisWindow).height,
      moreOrLessEquals(alone),
    );

    // It takes all that a shaded or closed playlist leaves.
    shell.toggleShade(SkinWindow.pl);
    await tester.pump();
    expect(rect(VisWindow).top, rect(PlWindow).bottom);
    shell.setOpen(SkinWindow.pl, false);
    await tester.pump();
    expect(rect(VisWindow).top, rect(EqWindow).bottom);

    shell.setOpen(SkinWindow.vis, false);
    await tester.pump();
    expect(find.byType(VisWindow), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets("the visualizer's close button closes it", (tester) async {
    shell.setVisOpen(true);
    await pump(tester);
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
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool("amped.mobile_vis_open"), isTrue);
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

    // With no room under the other two, it shares the playlist's column.
    shell.setVisOpen(true);
    await tester.pump();
    expect(rect(VisWindow).left, rect(MainWindowView).right);
    expect(rect(VisWindow).top, rect(PlWindow).bottom);

    // The room a closed equalizer leaves goes to it instead.
    shell.setOpen(SkinWindow.eq, false);
    await tester.pump();
    expect(rect(VisWindow).left, rect(MainWindowView).left);
    expect(rect(VisWindow).top, rect(MainWindowView).bottom);

    // With the playlist closed it takes the playlist's, which is larger.
    shell.setOpen(SkinWindow.pl, false);
    await tester.pump();
    expect(find.byType(VisWindow), findsOneWidget);
    expect(rect(VisWindow).left, rect(MainWindowView).right);
    expect(rect(VisWindow).top, rect(MainWindowView).top);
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
      final main = tester.getRect(find.byType(MainWindowView));
      final playlist = tester.getRect(find.byType(PlWindow));
      expect(main.width, 550);
      final windows = main.expandToInclude(playlist);
      expect(windows.height, screen.width > screen.height ? 464 : 928);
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
    // Near the far corner of the area, well outside the 9x9 picture.
    final corner = tester.getRect(menu).bottomRight - const Offset(3, 3);
    await tester.tapAt(corner);
    await tester.pumpAndSettle();
    expect(find.text(text.aboutAmpedTitle), findsOneWidget);
  });

  testWidgets("the Media Library opens from the menu, and closes", (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text.mediaLibrary));
    await tester.pumpAndSettle();
    expect(find.text(text.mobileAddMediaSource), findsOneWidget);

    // The skin's frame closes it.
    await tester.tap(find.byKey(const ValueKey("library-close")));
    await tester.pumpAndSettle();
    expect(find.byType(MainWindowView), findsOneWidget);
    expect(find.text(text.mobileAddMediaSource), findsNothing);
  });

  testWidgets("skins are reached from the main menu, not Preferences", (
    tester,
  ) async {
    await pump(tester);
    shell.showPreferences();
    await tester.pumpAndSettle();
    expect(find.text(text.mobileCrossfade), findsOneWidget);
    expect(find.text(text.skins), findsNothing);
  });

  testWidgets("every entry of the main menu has an icon", (tester) async {
    await pump(tester);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    final entries = tester.widgetList<ListTile>(find.byType(ListTile)).toList();
    expect(entries, isNotEmpty);
    for (final entry in entries) {
      final label = (entry.title! as Text).data!;
      expect((entry.leading! as Icon).icon, shell.menuIcons[label]);
    }
    // The shown playlist is ticked, past its icon.
    expect(find.byIcon(Icons.check), findsNWidgets(2));
  });
}
