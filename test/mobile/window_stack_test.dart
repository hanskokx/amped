import "package:amped/src/mobile/mobile_player_screen.dart";
import "package:amped/src/mobile/mobile_services.dart";
import "package:amped/src/mobile/mobile_shell.dart";
import "package:amped/src/mobile/mobile_window_stack.dart";
import "package:amped/src/mobile/mobile_window_stack_view.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/window_layout_state.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/gestures.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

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

const _main = SkinWindow.main, _eq = SkinWindow.eq, _pl = SkinWindow.pl;
const _vis = SkinWindow.vis, _art = SkinWindow.albumArt;
const _library = SkinWindow.library;

/// A phone held upright, with every window open and none resized.
StackMetrics _phone(Map<SkinWindow, WindowSpec> specs) => StackMetrics(
  singleColumn: true,
  columnHeight: 600,
  columnWidth: 275,
  specs: specs,
);

/// A tablet whose columns hold 410 skin pixels.
StackMetrics _tablet(Map<SkinWindow, WindowSpec> specs) => StackMetrics(
  singleColumn: false,
  columnHeight: 410,
  columnWidth: 275,
  sideWidth: 275,
  maximumWidth: 590,
  specs: specs,
);

WindowSpec _playlist({double? resized, double? width}) => WindowSpec.resizable(
  minHeight: 116,
  height: 116,
  resized: resized,
  fills: 232,
  width: width,
);

WindowSpec _visualizer({double? resized, double? width}) =>
    WindowSpec.resizable(
      minHeight: 116,
      height: 145,
      resized: resized,
      fills: 600,
      width: width,
    );

WindowSpec _mediaLibrary({double? resized}) =>
    WindowSpec.resizable(minHeight: 232, height: 348, resized: resized);

const _small = WindowSpec.fixed(116);

void main() {
  group("the arrangement", () {
    test("a single column takes every window, however tall", () {
      final shown = _phone({
        _main: _small,
        _eq: _small,
        _pl: _playlist(),
        _library: _mediaLibrary(),
      }).arrange(WindowStack.defaultColumns);
      expect(shown.columns, [
        [_main, _eq, _pl, _library],
      ]);
      // One after the other, with no room needed for them all.
      expect(shown.places[_library]!.rect.top, 348);
    });

    test("what a column can't hold cascades along", () {
      final metrics = _tablet({
        _main: _small,
        _eq: _small,
        _vis: const WindowSpec.fixed(290),
        _pl: _playlist(resized: 300),
        _library: _mediaLibrary(resized: 300),
      });
      final shown = metrics.arrange([
        [_vis, _main, _eq],
        [_pl],
        [_library],
      ]);
      // The equalizer moves on, which pushes the playlist on, which pushes
      // the library on.
      expect(shown.columns, [
        [_vis, _main],
        [_eq],
        [_pl],
        [_library],
      ]);
    });

    test("a window being dropped is cut down to fit where it goes", () {
      final metrics = _tablet({
        _main: _small,
        _eq: _small,
        _pl: _playlist(resized: 380),
      });
      final columns = [
        [_main, _pl, _eq],
      ];
      final held = metrics.arrange(columns, held: _pl);
      expect(held.places[_pl]!.column, 0);
      expect(held.places[_pl]!.rect.height, 410 - 116);
      expect(held.places[_eq]!.column, 1);
      // Not being dropped, it keeps its height and moves on.
      final left = metrics.arrange(columns);
      expect(left.places[_pl]!.column, 1);
      expect(left.places[_pl]!.rect.height, 380);
    });

    test("one that can't be cut down enough starts the next column", () {
      final shown =
          _tablet({
            _main: _small,
            _eq: _small,
            _library: _mediaLibrary(),
          }).arrange([
            [_main, _eq, _library],
          ], held: _library);
      expect(shown.places[_library]!.column, 1);
      expect(shown.places[_library]!.rect.height, 348);
    });

    test("resizable windows keep their least heights", () {
      final shown = _tablet({
        _pl: _playlist(resized: 20),
        _library: _mediaLibrary(resized: 20),
      }).arrange(WindowStack.defaultColumns);
      expect(shown.places[_pl]!.rect.height, 116);
      expect(shown.places[_library]!.rect.height, 232);
    });

    test("a widened window pushes aside what it would cover", () {
      // Each sits at the top of its column, so none can span another.
      final shown =
          _tablet({
            _main: _small,
            _pl: _playlist(width: 400),
            _library: const WindowSpec.resizable(
              minHeight: 232,
              height: 232,
              width: 900,
            ),
          }).arrange([
            [_main],
            [_pl],
            [_library],
          ]);
      expect(shown.lefts, [0, 275, 675]);
      expect(shown.places[_library]!.rect.width, 590);
    });

    test("a widened window spans the column beside it where that has room", () {
      // The library ends above the playlist, which is under it.
      final shown =
          _tablet({
            _main: _small,
            _eq: _small,
            _pl: _playlist(resized: 150, width: 550),
            _library: const WindowSpec.resizable(
              minHeight: 116,
              height: 116,
              width: 0,
            ),
          }).arrange([
            [_main, _eq, _pl],
            [_library],
          ]);
      expect(shown.lefts, [0, 275]);
      expect(shown.places[_pl]!.rect.width, 550);
      expect(shown.places[_library]!.rect.left, 275);
      expect(shown.size.width, 550);
    });

    test("the media library and visualizer span the next column too", () {
      const short = WindowSpec.resizable(
        minHeight: 116,
        height: 116,
        width: 0,
      );
      final library =
          _tablet({
            _main: _small,
            _eq: _small,
            _library: const WindowSpec.resizable(
              minHeight: 116,
              height: 116,
              resized: 150,
              width: 550,
            ),
            _vis: _visualizer(resized: 116),
          }).arrange([
            [_main, _eq, _library],
            [_vis],
          ]);
      expect(library.places[_library]!.rect.width, 550);
      expect(library.places[_vis]!.rect.left, 275);
      expect(library.size.width, 550);

      final vis =
          _tablet({
            _main: _small,
            _eq: _small,
            _vis: _visualizer(resized: 150, width: 550),
            _library: short,
          }).arrange([
            [_main, _eq, _vis],
            [_library],
          ]);
      expect(vis.places[_vis]!.rect.width, 550);
      expect(vis.places[_library]!.rect.left, 275);
      expect(vis.size.width, 550);

      // A window that reaches the height of the span is pushed aside by it.
      final pushed =
          _tablet({
            _main: _small,
            _eq: _small,
            _vis: _visualizer(resized: 150, width: 550),
            _library: const WindowSpec.resizable(
              minHeight: 232,
              height: 300,
              width: 0,
            ),
          }).arrange([
            [_main, _eq, _vis],
            [_library],
          ]);
      expect(pushed.places[_library]!.rect.left, 550);
    });

    test("what fits above a widened window stays beside the main one", () {
      final specs = {
        _main: _small,
        _eq: _small,
        _pl: _playlist(),
        _vis: _visualizer(resized: 290, width: 550),
      };
      final both = _tablet(specs).arrange([
        [_main, _vis],
        [_eq, _pl],
      ]);
      // The equalizer fits above the visualizer; the playlist under it would
      // not, so it goes past.
      expect(both.places[_eq]!.rect.topLeft, const Offset(275, 0));
      expect(both.places[_pl]!.rect.left, 550);
      expect(both.columns, [
        [_main, _vis],
        [_eq],
        [_pl],
      ]);

      // A playlist on top has the room above the visualizer to fill.
      final playlist = _tablet(specs).arrange([
        [_main, _vis],
        [_pl, _eq],
      ]);
      expect(
        playlist.places[_pl]!.rect,
        const Rect.fromLTWH(275, 0, 275, 116),
      );
      expect(playlist.places[_eq]!.rect.left, 550);
    });

    test("the visualizer fills what shaded windows leave", () {
      const shaded = WindowSpec.fixed(14);
      final specs = {_main: _small, _eq: shaded, _pl: shaded};
      Rect vis(
        Map<SkinWindow, WindowSpec> specs, [
        List<List<SkinWindow>> columns = WindowStack.defaultColumns,
      ]) => _phone(specs).arrange(columns).places[_vis]!.rect;

      expect(vis({...specs, _vis: _visualizer()}).height, 600 - 116 - 14 - 14);
      // A shaded playlist under it stays on the screen too.
      final above = vis(
        {...specs, _vis: _visualizer()},
        [
          [_main, _eq, _vis, _pl],
        ],
      );
      expect(above.height, 600 - 116 - 14 - 14);
      // So does a resized playlist above it, but not one given a size once.
      expect(
        vis({
          ...specs,
          _pl: _playlist(resized: 200),
          _vis: _visualizer(),
        }).height,
        600 - 116 - 14 - 200,
      );
      expect(vis({...specs, _vis: _visualizer(resized: 150)}).height, 150);
    });

    test("an unsized playlist fills its column before the visualizer", () {
      final shown =
          _phone({
            _main: _small,
            _vis: _visualizer(),
            _pl: _playlist(),
          }).arrange([
            [_main, _vis, _pl],
          ]);
      expect(shown.places[_vis]!.rect.height, 145);
      expect(shown.places[_pl]!.rect.height, 232 - 116);
    });

    test("an opened window that doesn't fit its place goes under others", () {
      final metrics = _tablet({
        _main: _small,
        _eq: _small,
        _pl: _playlist(),
        _library: _mediaLibrary(),
      });
      // Too tall for the first column, and then for what is under the
      // equalizer, so it starts a column of its own.
      final columns = metrics.placeOpened([
        [_main, _pl, _library],
        [_eq],
      ], _library);
      expect(columns, [
        [_main, _pl],
        [_eq],
        [_library],
      ]);
      // One that fits where it was kept is left there.
      final small = _tablet({
        _main: _small,
        _eq: _small,
        _pl: _playlist(),
        _library: _mediaLibrary(resized: 232),
      });
      expect(
        small.placeOpened([
          [_library, _main],
          [_pl, _eq],
        ], _library),
        isNull,
      );
    });

    test("closed windows keep their places", () {
      final kept = StackMetrics.keepClosed(
        [
          [_pl, _main],
        ],
        [
          [_main, _eq],
          [_pl, _vis],
          [_art, _library],
        ],
      );
      expect(WindowStack.tidy(kept), [
        // The window neither list names goes last.
        [_pl, _vis, _art, _library, _main, _eq, SkinWindow.video],
      ]);
    });
  });

  group("on the screen", () {
    late MobileShell shell;
    late AppLocalizations text;

    MobileShell makeShell(
      ClassicSkinData skin, {
      WindowLayoutState layout = const WindowLayoutState(
        eqOpen: true,
        plOpen: true,
      ),
    }) {
      final player = PlayerAssembly.create(
        store: MemoryKeyValueStore(),
        engine: AudioEngine(),
        layout: layout,
      );
      MobileServices.register(
        player: player,
        sources: LibrarySourceManager(
          store: settings,
          local: MediaLibrary(),
          credentials: _Credentials(),
        ),
      );
      return MobileShell(
        player: player,
        skins: _Skins(ClassicSkin(const SkinInfo(name: "Base"), skin)),
        localizations: text,
        persistence: scratchPersistence(player),
      );
    }

    late ClassicSkinData skin;

    setUp(() async {
      if (Injector.instance.isRegistered<KeyValueStore>()) {
        await Injector.instance.unregister<KeyValueStore>();
      }
      settings = MemoryKeyValueStore();
      Injector.instance.registerSingleton<KeyValueStore>(settings);
      text = await AppLocalizations.delegate.load(const Locale("en"));
      skin = await loadBaseSkin();
      shell = makeShell(skin);
    });

    const phone = Size(400, 850);
    const tablet = Size(1180, 820);

    Future<void> pump(WidgetTester tester, {Size screen = phone}) async {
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
      await tester.pumpAndSettle();
    }

    Finder window(SkinWindow which) =>
        find.byKey(ValueKey("window-${which.name}"));
    Rect rect(WidgetTester tester, SkinWindow which) =>
        tester.getRect(window(which));
    final dropLine = find.byKey(const ValueKey("drop-line"));

    /// Skin pixels on the screen.
    double scaleOf(WidgetTester tester) => rect(tester, _main).width / 275;

    /// The open windows in the order they show, top down and left to right.
    List<SkinWindow> order(WidgetTester tester) {
      final open = [
        for (final which in stackWindows)
          if (window(which).evaluate().isNotEmpty) which,
      ];
      return open..sort((a, b) {
        final first = rect(tester, a), second = rect(tester, b);
        return (first.left - second.left).abs() > 1
            ? first.left.compareTo(second.left)
            : first.top.compareTo(second.top);
      });
    }

    /// Long-presses [which]'s title bar and takes it to [to].
    Future<TestGesture> pickUp(
      WidgetTester tester,
      SkinWindow which,
      Offset to,
    ) async {
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(ValueKey("title-${which.name}"))),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await gesture.moveTo(to);
      await tester.pump();
      return gesture;
    }

    Future<void> letGo(WidgetTester tester, TestGesture gesture) async {
      await gesture.up();
      await tester.pump();
      await tester.pump(MobileWindowStackView.spring);
      await tester.pumpAndSettle();
    }

    Future<void> stretch(
      WidgetTester tester,
      SkinWindow which,
      Offset by,
    ) async {
      final handle = find.byKey(ValueKey("resize-${which.name}"));
      final corner = tester.getRect(handle).bottomRight - const Offset(6, 6);
      final gesture = await tester.startGesture(corner);
      // Past the slop, then on to where it goes.
      await gesture.moveBy(Offset(0, by.dy.sign * 30));
      await tester.pump();
      await gesture.moveTo(corner + by);
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
    }

    testWidgets("a long press on a title bar moves a window down", (
      tester,
    ) async {
      await pump(tester);
      expect(order(tester), [_main, _eq, _pl]);
      final playlist = rect(tester, _pl);

      // Past the middle of the playlist, which has moved up by then.
      final gesture = await pickUp(
        tester,
        _eq,
        Offset(200, playlist.center.dy + 20),
      );
      await tester.pump(const Duration(milliseconds: 600));
      // The playlist has made room, and a line shows where it would go.
      expect(
        rect(tester, _pl).top,
        moreOrLessEquals(rect(tester, _main).bottom),
      );
      expect(dropLine, findsOneWidget);
      expect(
        tester.getCenter(dropLine).dy,
        moreOrLessEquals(rect(tester, _pl).bottom, epsilon: 2),
      );
      await letGo(tester, gesture);

      expect(order(tester), [_main, _pl, _eq]);
      expect(rect(tester, _eq).top, moreOrLessEquals(rect(tester, _pl).bottom));
      expect(dropLine, findsNothing);
      // The closed video window keeps its place under the main one.
      expect(shell.windows.columns.expand((c) => c).take(3), [
        _main,
        SkinWindow.video,
        _pl,
      ]);
    });

    testWidgets("windows spring out of the way", (tester) async {
      await pump(tester);
      final before = rect(tester, _main).top;
      final height = rect(tester, _eq).height;
      // The equalizer over the main window: it makes room below.
      final gesture = await pickUp(tester, _eq, const Offset(200, 20));
      expect(rect(tester, _main).top, before);
      var furthest = 0.0;
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (rect(tester, _main).top > furthest) {
          furthest = rect(tester, _main).top;
        }
      }
      // It swings past its place and back.
      expect(furthest, greaterThan(before + height + 1));
      expect(rect(tester, _main).top, moreOrLessEquals(before + height));
      await letGo(tester, gesture);
      expect(order(tester), [_eq, _main, _pl]);
    });

    testWidgets("the main window can be moved too", (tester) async {
      await pump(tester);
      final gesture = await pickUp(
        tester,
        _main,
        Offset(200, rect(tester, _eq).center.dy + 10),
      );
      await letGo(tester, gesture);
      expect(order(tester), [_eq, _main, _pl]);
    });

    testWidgets("a window put back where it was changes nothing", (
      tester,
    ) async {
      await pump(tester);
      final start = tester.getCenter(find.byKey(const ValueKey("title-eq")));
      final gesture = await pickUp(tester, _eq, start + const Offset(30, 5));
      await letGo(tester, gesture);
      expect(shell.windows.columns, WindowStack.defaultColumns);
    });

    testWidgets("a double tap still shades, and a short drag moves nothing", (
      tester,
    ) async {
      await pump(tester);
      final title = find.byKey(const ValueKey("title-eq"));
      await tester.drag(title, const Offset(0, 200));
      await tester.pumpAndSettle();
      expect(shell.windows.columns, WindowStack.defaultColumns);
      await tester.tap(title);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(title);
      await tester.pumpAndSettle();
      expect(shell.player.eqShade, isTrue);
    });

    testWidgets("dragging near the bottom scrolls the phone's stack", (
      tester,
    ) async {
      shell
        ..setOpen(_art, true)
        ..setOpen(_library, true);
      await pump(tester);
      final gesture = await pickUp(tester, _eq, const Offset(200, 845));
      for (var i = 0; i < 100; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(rect(tester, _main).top, lessThan(-300));
      await letGo(tester, gesture);
      expect(order(tester).last, _eq);
    });

    testWidgets("the windows show down past the home indicator", (
      tester,
    ) async {
      const indicator = 34.0;
      tester.view.padding = const FakeViewPadding(bottom: indicator);
      tester.view.viewPadding = const FakeViewPadding(bottom: indicator);
      shell.setOpen(_library, true);
      await pump(tester);
      final stack = find.byKey(const ValueKey("window-stack"));
      expect(tester.getRect(stack).bottom, phone.height);

      // The last one can still be scrolled clear of the indicator.
      await tester.drag(stack, const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(
        rect(tester, _library).bottom,
        moreOrLessEquals(phone.height - indicator, epsilon: 1),
      );
    });

    testWidgets("a phone scrolls to windows below the screen", (tester) async {
      shell.setOpen(_library, true);
      await pump(tester);
      expect(rect(tester, _library).top, greaterThan(800));
      // By the main window, which has nothing of its own to drag there.
      await tester.dragFrom(const Offset(200, 60), const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(rect(tester, _library).bottom, lessThanOrEqualTo(851));
      expect(rect(tester, _main).bottom, lessThan(0));
    });

    testWidgets("the playlist with nothing to scroll lets the page scroll", (
      tester,
    ) async {
      shell.setOpen(_art, true);
      await pump(tester);
      await tester.dragFrom(
        rect(tester, _pl).center,
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      expect(rect(tester, _main).top, lessThan(0));
    });

    testWidgets("a long playlist scrolls itself and still takes long presses", (
      tester,
    ) async {
      await tester.runAsync(
        () => shell.player.playlist.add([
          for (var i = 0; i < 60; i++) "http://$i.example/",
        ]),
      );
      shell.setOpen(_art, true);
      await pump(tester);
      final top = rect(tester, _main).top;
      final list = find.byKey(const ValueKey("playlist-touch-list"));
      await tester.drag(list, const Offset(0, -150));
      await tester.pumpAndSettle();
      expect(rect(tester, _main).top, top);
      await tester.longPressAt(tester.getTopLeft(list) + const Offset(100, 20));
      await tester.pump(const Duration(milliseconds: 400));
      expect(shell.player.playlist.selected, hasLength(1));
      expect(shell.windows.columns, WindowStack.defaultColumns);
    });

    testWidgets("dragging a slider doesn't scroll the windows", (tester) async {
      shell.setOpen(_art, true);
      await pump(tester);
      final eq = rect(tester, _eq);
      final scale = scaleOf(tester);
      final preamp = shell.player.preamp;
      await tester.dragFrom(
        eq.topLeft + const Offset(27, 69) * scale,
        const Offset(0, -80),
      );
      await tester.pumpAndSettle();
      expect(shell.player.preamp, isNot(preamp));
      expect(rect(tester, _eq), eq);
    });

    testWidgets("scrolling from a button doesn't press it", (tester) async {
      shell.setOpen(_art, true);
      await pump(tester);
      final eq = rect(tester, _eq);
      final scale = scaleOf(tester);
      final on = shell.player.eqEnabled;
      // The equalizer's ON button.
      final button = eq.topLeft + const Offset(27, 24) * scale;
      await tester.dragFrom(button, const Offset(0, -150));
      await tester.pumpAndSettle();
      expect(rect(tester, _eq).top, lessThan(eq.top));
      expect(shell.player.eqEnabled, on);
      await tester.tapAt(button - Offset(0, eq.top - rect(tester, _eq).top));
      await tester.pumpAndSettle();
      expect(shell.player.eqEnabled, !on);
    });

    testWidgets("the handle stretches a phone's playlist downward only", (
      tester,
    ) async {
      await pump(tester);
      final before = rect(tester, _pl);
      await stretch(tester, _pl, const Offset(60, -400));
      // No lower than the main window.
      expect(
        rect(tester, _pl).height,
        moreOrLessEquals(rect(tester, _main).height),
      );
      expect(rect(tester, _pl).width, before.width);
      expect(rect(tester, _pl).top, before.top);

      await stretch(tester, _pl, const Offset(0, 100));
      expect(
        rect(tester, _pl).height,
        moreOrLessEquals(
          rect(tester, _main).height + 100,
          epsilon: 2 * scaleOf(tester),
        ),
      );
      expect(shell.windows.sizeOf(_pl)!.width, 0);
    });

    testWidgets("touching and holding the corner takes hold of it", (
      tester,
    ) async {
      await pump(tester);
      final before = rect(tester, _pl);
      final outline = find.byKey(const ValueKey("resizing-pl"));
      final corner =
          tester.getRect(find.byKey(const ValueKey("resize-pl"))).bottomRight -
          const Offset(6, 6);

      // Held and let go, nothing changes.
      var gesture = await tester.startGesture(corner);
      await tester.pump(const Duration(milliseconds: 100));
      expect(outline, findsNothing);
      await tester.pump(kLongPressTimeout);
      expect(outline, findsOneWidget);
      // A finger's tremble is no drag.
      await gesture.moveBy(const Offset(0, -1));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(outline, findsNothing);
      expect(rect(tester, _pl), before);
      expect(shell.windows.sizeOf(_pl), isNull);

      // Held, then dragged, it is resized.
      gesture = await tester.startGesture(corner);
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await gesture.moveTo(corner - const Offset(0, 120));
      await tester.pump();
      expect(outline, findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        rect(tester, _pl).height,
        moreOrLessEquals(before.height - 120, epsilon: 2 * scaleOf(tester)),
      );
      expect(shell.windows.columns, WindowStack.defaultColumns);
    });

    testWidgets("stretched past the screen, the phone scrolls along", (
      tester,
    ) async {
      await pump(tester);
      final handle = find.byKey(const ValueKey("resize-pl"));
      final corner = tester.getRect(handle).bottomRight - const Offset(6, 6);
      final gesture = await tester.startGesture(corner);
      await gesture.moveBy(const Offset(0, -30));
      await gesture.moveTo(Offset(corner.dx, 848));
      for (var i = 0; i < 100; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      final scale = scaleOf(tester);
      // All of the screen but two shaded windows' worth.
      expect(
        rect(tester, _pl).height,
        moreOrLessEquals(((850 / scale).floor() - 28) * scale, epsilon: 1),
      );
      expect(rect(tester, _main).top, lessThan(0));
    });

    testWidgets("with the rest shaded, the visualizer fills and resizes", (
      tester,
    ) async {
      shell.setOpen(_vis, true);
      await pump(tester);
      shell
        ..toggleShade(_eq)
        ..toggleShade(_pl);
      await tester.pumpAndSettle();
      final scale = scaleOf(tester);
      final filled = rect(tester, _vis);
      expect(filled.top, moreOrLessEquals(rect(tester, _pl).bottom));
      expect(filled.bottom, moreOrLessEquals(850, epsilon: scale));

      await stretch(tester, _vis, const Offset(0, -150));
      expect(
        rect(tester, _vis).height,
        moreOrLessEquals(filled.height - 150, epsilon: 2 * scale),
      );
      expect(shell.windows.sizeOf(_vis), isNotNull);
      // No lower than the main window.
      await stretch(tester, _vis, const Offset(0, -800));
      expect(rect(tester, _vis).height, moreOrLessEquals(116 * scale));
    });

    testWidgets("the album art resizes down to the main window's height", (
      tester,
    ) async {
      shell.setOpen(_art, true);
      await pump(tester);
      await tester.ensureVisible(find.byKey(const ValueKey("resize-albumArt")));
      await tester.pumpAndSettle();
      final scale = scaleOf(tester);
      final before = rect(tester, _art);
      expect(before.height, moreOrLessEquals(290 * scale));

      await stretch(tester, _art, const Offset(60, -500));
      expect(rect(tester, _art).height, moreOrLessEquals(116 * scale));
      expect(rect(tester, _art).width, before.width);
      expect(shell.albumArtSize, const Size(275, 116));

      await stretch(tester, _art, const Offset(0, 100));
      expect(
        rect(tester, _art).height,
        moreOrLessEquals(116 * scale + 100, epsilon: 2 * scale),
      );
    });

    testWidgets("the library is at least twice as tall as the main window", (
      tester,
    ) async {
      shell.setOpen(_library, true);
      await pump(tester);
      await tester.ensureVisible(window(_library));
      await tester.pumpAndSettle();
      await stretch(tester, _library, const Offset(0, -500));
      expect(
        rect(tester, _library).height,
        moreOrLessEquals(rect(tester, _main).height * 2),
      );
    });

    testWidgets("the video window resizes from its corner", (tester) async {
      shell = makeShell(
        skin,
        layout: const WindowLayoutState(
          eqOpen: true,
          plOpen: true,
          videoOpen: true,
        ),
      );
      await pump(tester);
      await tester.ensureVisible(find.byKey(const ValueKey("resize-video")));
      await tester.pumpAndSettle();
      final scale = scaleOf(tester);
      // No video plays: as tall as a 16:9 picture asks.
      expect(
        rect(tester, SkinWindow.video).height,
        moreOrLessEquals(202 * scale),
      );

      await stretch(tester, SkinWindow.video, const Offset(0, 100));
      expect(
        rect(tester, SkinWindow.video).height,
        moreOrLessEquals(202 * scale + 100, epsilon: 2 * scale),
      );
      expect(shell.windows.sizeOf(SkinWindow.video), isNotNull);

      // No shorter than the least resizable window.
      await stretch(tester, SkinWindow.video, const Offset(0, -1000));
      expect(
        rect(tester, SkinWindow.video).height,
        moreOrLessEquals(116 * scale),
      );
    });

    testWidgets("a tablet's handle stretches down and to the right", (
      tester,
    ) async {
      await pump(tester, screen: tablet);
      final before = rect(tester, _pl);
      await stretch(tester, _pl, const Offset(110, 100));
      final after = rect(tester, _pl);
      // In the frame's steps of 25 skin pixels, at double size.
      expect(after.width, before.width + 100);
      expect(after.height, before.height + 100);
      await stretch(tester, _pl, const Offset(-500, -500));
      expect(rect(tester, _pl).size, rect(tester, _main).size);
    });

    for (final (name, screen) in const [
      ("a phone on its side", Size(850, 400)),
      ("a tablet held upright", Size(820, 1180)),
      ("a tablet on its side", tablet),
    ]) {
      testWidgets("on $name, windows widen to two columns", (tester) async {
        shell
          ..setOpen(_vis, true)
          ..setOpen(_art, true);
        await pump(tester, screen: screen);
        final column = rect(tester, _main).width;
        for (final which in [_pl, _vis, _art]) {
          await tester.ensureVisible(
            find.byKey(ValueKey("resize-${which.name}")),
          );
          await tester.pumpAndSettle();
          final handle = find.byKey(ValueKey("resize-${which.name}"));
          final corner =
              tester.getRect(handle).bottomRight - const Offset(6, 6);
          final gesture = await tester.startGesture(corner);
          await gesture.moveBy(const Offset(30, 0));
          await tester.pump();
          // Held at the screen's edge, the windows scroll along under it.
          await gesture.moveTo(Offset(screen.width - 2, corner.dy));
          for (var i = 0; i < 100; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          await gesture.up();
          await tester.pumpAndSettle();
          expect(
            rect(tester, which).width,
            greaterThanOrEqualTo(column * 2 - 1),
            reason: which.name,
          );
        }
      });
    }

    testWidgets("a split screen's half fills across, and resizes only down", (
      tester,
    ) async {
      shell.setOpen(_vis, true);
      // A width kept from where windows could be widened.
      shell.windows.resize(_pl, const Size(550, 116));
      const half = Size(448, 440);
      await pump(tester, screen: half);
      for (final which in [_main, _eq, _pl]) {
        expect(
          rect(tester, which).width,
          moreOrLessEquals(half.width, epsilon: 1),
          reason: which.name,
        );
      }
      expect(
        rect(tester, _eq).top,
        moreOrLessEquals(rect(tester, _main).bottom),
      );

      await tester.ensureVisible(find.byKey(const ValueKey("resize-pl")));
      await tester.pumpAndSettle();
      final before = rect(tester, _pl);
      await stretch(tester, _pl, const Offset(-200, 60));
      expect(rect(tester, _pl).width, before.width);
      expect(rect(tester, _pl).height, greaterThan(before.height));
      expect(tester.takeException(), isNull);
    });

    testWidgets("a slow diagonal start still resizes, and scrolls nothing", (
      tester,
    ) async {
      // Wide enough that the finger stays clear of the edge, which scrolls.
      shell.setOpen(_library, true);
      await pump(tester, screen: const Size(1500, 820));
      final before = rect(tester, _pl);
      final main = rect(tester, _main);
      final corner =
          tester.getRect(find.byKey(const ValueKey("resize-pl"))).bottomRight -
          const Offset(6, 6);
      final gesture = await tester.startGesture(corner);
      for (var i = 1; i <= 10; i++) {
        await gesture.moveTo(corner + Offset(11.0 * i, 6.0 * i));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(rect(tester, _pl).width, before.width + 100);
      expect(rect(tester, _pl).height, before.height + 60);
      expect(rect(tester, _main), main);
    });

    testWidgets("a window closed while held is let go", (tester) async {
      await pump(tester);
      final gesture = await pickUp(tester, _eq, const Offset(200, 600));
      shell.setOpen(_eq, false);
      await tester.pumpAndSettle();
      expect(window(_eq), findsNothing);
      expect(dropLine, findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();
      // The next one can be picked up.
      final next = await pickUp(
        tester,
        _main,
        Offset(200, rect(tester, _pl).center.dy + 20),
      );
      await letGo(tester, next);
      expect(order(tester), [_pl, _main]);
    });

    testWidgets("a tablet scrolls across to what doesn't fit", (tester) async {
      shell
        ..setOpen(_art, true)
        ..setOpen(_library, true);
      await pump(tester, screen: tablet);
      expect(rect(tester, _art).left, greaterThanOrEqualTo(1100));
      await tester.dragFrom(const Offset(300, 700), const Offset(-2000, 0));
      await tester.pumpAndSettle();
      expect(rect(tester, _library).right, lessThanOrEqualTo(1181));
      expect(rect(tester, _main).right, lessThan(0));
    });

    testWidgets("dropping into a full column pushes the rest along", (
      tester,
    ) async {
      shell
        ..setOpen(_art, true)
        ..windows.resize(_pl, const Size(275, 300));
      await pump(tester, screen: tablet);
      expect(order(tester), [_main, _eq, _pl, _art]);
      await tester.ensureVisible(window(_art));
      await tester.pumpAndSettle();
      final second = rect(tester, _pl);
      // The album art onto the top of the playlist's column.
      final gesture = await pickUp(
        tester,
        _art,
        Offset(second.center.dx, second.top + 10),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(rect(tester, _pl).left, greaterThan(second.left + 100));
      expect(dropLine, findsOneWidget);
      await letGo(tester, gesture);
      expect(order(tester), [_main, _eq, _art, _pl]);
      expect(rect(tester, _art).left, second.left);
      expect(rect(tester, _pl).left, rect(tester, _art).right);
      // The pushed one keeps its size.
      expect(rect(tester, _pl).height, second.height);
    });

    testWidgets("a window dropped where it can't fit is cut down to fit", (
      tester,
    ) async {
      shell.windows.resize(_pl, const Size(275, 380));
      await pump(tester, screen: tablet);
      // Under the main window and equalizer.
      final gesture = await pickUp(tester, _pl, const Offset(300, 700));
      await letGo(tester, gesture);
      expect(rect(tester, _pl).left, rect(tester, _main).left);
      expect(rect(tester, _pl).top, rect(tester, _eq).bottom);
      expect(rect(tester, _pl).bottom, lessThanOrEqualTo(820));
      expect(shell.windows.sizeOf(_pl)!.height, (820 / 2) - 232);
    });

    testWidgets("a tablet can start a new column", (tester) async {
      await pump(tester, screen: tablet);
      final playlist = rect(tester, _pl);
      final gesture = await pickUp(
        tester,
        _eq,
        Offset(playlist.right + 20, 300),
      );
      await letGo(tester, gesture);
      expect(rect(tester, _eq).left, rect(tester, _pl).right);
      expect(shell.windows.columns.first, [_main, SkinWindow.video]);
    });

    testWidgets("opening a window leaves the open ones where they are", (
      tester,
    ) async {
      // The library's place is under the playlist, which has no room for it.
      shell.windows
        ..arrange([
          [_main, _pl, _library],
          [_eq],
        ])
        ..resize(_library, const Size(275, 232));
      await pump(tester, screen: tablet);

      shell.setOpen(_library, true);
      await tester.pumpAndSettle();

      expect(rect(tester, _eq).top, rect(tester, _main).top);
      expect(rect(tester, _pl).left, rect(tester, _main).left);
      expect(rect(tester, _library).left, rect(tester, _eq).left);
      expect(rect(tester, _library).top, rect(tester, _eq).bottom);

      // Where it went is where it stays.
      shell.setOpen(_library, false);
      await tester.pumpAndSettle();
      shell.setOpen(_library, true);
      await tester.pumpAndSettle();
      expect(rect(tester, _library).top, rect(tester, _eq).bottom);
    });

    testWidgets("every window but the main one is toggled from the menu", (
      tester,
    ) async {
      await pump(tester, screen: tablet);
      Future<void> choose(String label) async {
        await tester.ensureVisible(window(_main));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey("main-menu")));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
      }

      for (final (which, label) in [
        (_art, text.albumArt),
        (_vis, text.visualizerTitle),
        (_library, text.mediaLibrary),
        (_eq, text.equalizer),
        (_pl, text.playlistEditor),
      ]) {
        final open = shell.isWindowVisible(which);
        await choose(label);
        expect(shell.isWindowVisible(which), !open, reason: label);
        expect(window(which), open ? findsNothing : findsOneWidget);
      }
      expect(window(_main), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets("the frames' close buttons close the art and library", (
      tester,
    ) async {
      for (final which in [_art, _library]) {
        shell.setOpen(which, true);
        await pump(tester, screen: const Size(1900, 820));
        final frame = rect(tester, which);
        await tester.tapAt(
          frame.topLeft + const Offset(268, 7) * scaleOf(tester),
        );
        await tester.pumpAndSettle();
        expect(window(which), findsNothing);
        expect(shell.isWindowVisible(which), isFalse);
      }
    });

    testWidgets("every window but the main one close from a finger's width", (
      tester,
    ) async {
      for (final which in [_art, _vis, _library, _eq, _pl]) {
        shell.setOpen(which, true);
        await pump(tester, screen: const Size(1900, 820));
        final frame = rect(tester, which);
        // Below the skin's nine-pixel button, and, where nothing is beside
        // it, well left of it too.
        final beside = which == _eq || which == _pl;
        await tester.tapAt(
          frame.topRight + Offset(beside ? -4 : -30, 24),
        );
        await tester.pumpAndSettle();
        expect(window(which), findsNothing, reason: which.name);
        expect(shell.isWindowVisible(which), isFalse);
      }
    });

    testWidgets("the main menu opens from well beyond its button", (
      tester,
    ) async {
      await pump(tester, screen: tablet);
      final frame = rect(tester, _main);
      final scale = scaleOf(tester);
      final menuOpen = find.text(text.mediaLibrary);
      // (x, y) in skin pixels, and whether the menu opens: its corner, its
      // foot down the window's edge, and not the display beside that.
      for (final (at, opens) in [
        (const Offset(28, 20), true),
        (const Offset(10, 33), true),
        (const Offset(28, 30), false),
      ]) {
        await tester.tapAt(frame.topLeft + at * scale);
        await tester.pumpAndSettle();
        expect(menuOpen, opens ? findsWidgets : findsNothing, reason: "$at");
        if (opens) {
          await tester.tapAt(const Offset(1, 1));
          await tester.pumpAndSettle();
        }
      }
    });

    testWidgets("the main window shades from well beyond its button", (
      tester,
    ) async {
      await pump(tester, screen: tablet);
      final frame = rect(tester, _main);
      final scale = scaleOf(tester);
      // (x, y) in skin pixels, and whether it shades: where the minimize and
      // close buttons would be, below the button, and the title bar's drag
      // area and the song title's row, which it leaves alone.
      for (final (at, shades) in [
        (const Offset(247, 20), true),
        (const Offset(272, 6), true),
        (const Offset(250, 16), true),
        (const Offset(238, 12), false),
        (const Offset(255, 30), false),
      ]) {
        final was = shell.player.windowShade;
        await tester.tapAt(frame.topLeft + at * scale);
        await tester.pumpAndSettle();
        expect(shell.player.windowShade, shades ? !was : was, reason: "$at");
        if (shell.player.windowShade != was) {
          shell.player.toggleWindowShade();
          await tester.pumpAndSettle();
        }
      }
    });

    testWidgets("a close target leaves the shade button beside it alone", (
      tester,
    ) async {
      for (final which in [_eq, _pl]) {
        shell.setOpen(which, true);
        await pump(tester, screen: const Size(1900, 820));
        bool shaded() =>
            which == _eq ? shell.player.eqShade : shell.player.plShade;
        for (final wasShaded in [false, true]) {
          expect(shaded(), wasShaded, reason: which.name);
          final frame = rect(tester, which);
          // The skin's shade button, left of its close button.
          await tester.tapAt(
            frame.topRight + const Offset(-16, 7) * scaleOf(tester),
          );
          await tester.pumpAndSettle();
          expect(shaded(), !wasShaded, reason: which.name);
          expect(window(which), findsOneWidget, reason: which.name);
        }
      }
    });

    testWidgets("the library moves by its title, clear of its close button", (
      tester,
    ) async {
      shell.setOpen(_library, true);
      await pump(tester, screen: const Size(1900, 820));
      final frame = rect(tester, _library);
      final title = tester.getRect(
        find.byKey(const ValueKey("title-library")),
      );
      expect(title.right, frame.right - 40);
      expect(title.top, frame.top);
      final gesture = await pickUp(
        tester,
        _library,
        Offset(rect(tester, _main).center.dx, 60),
      );
      await letGo(tester, gesture);
      expect(order(tester).first, _library);
    });

    testWidgets("order, columns, sizes and open windows are kept", (
      tester,
    ) async {
      await pump(tester, screen: tablet);
      shell.setOpen(_library, true);
      shell.setOpen(_vis, true);
      await tester.pumpAndSettle();
      await stretch(tester, _pl, const Offset(100, 60));
      final gesture = await pickUp(tester, _eq, const Offset(300, 40));
      await letGo(tester, gesture);
      final columns = shell.windows.columns;
      final size = shell.windows.sizeOf(_pl);
      // Where each is from the first, however far the screen is scrolled.
      Map<SkinWindow, Rect> places() {
        final from = rect(tester, _eq).topLeft;
        return {
          for (final which in order(tester))
            which: rect(tester, which).shift(-from),
        };
      }

      final shown = places();
      expect(columns.first.first, _eq);
      expect(size, isNotNull);

      await tester.pumpWidget(const SizedBox());
      shell = makeShell(skin);
      await shell.loadWindows();
      expect(shell.windows.columns, columns);
      expect(shell.windows.sizeOf(_pl), size);
      expect(shell.libraryOpen, isTrue);
      expect(shell.visOpen, isTrue);
      await pump(tester, screen: tablet);
      expect(places(), shown);
    });

    test("a saved arrangement that can't be read is forgotten", () async {
      await settings.setString(WindowStack.prefsKey, "not an arrangement");
      final stack = WindowStack();
      await stack.load();
      expect(stack.columns, WindowStack.defaultColumns);
    });
  });
}
