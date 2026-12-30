import "dart:async";

import "package:amped/src/app/app_injector.dart";
import "package:amped/src/mobile/mobile_app.dart";
import "package:amped/src/mobile/mobile_menu_guide.dart";
import "package:amped/src/mobile/mobile_services.dart";
import "package:amped/src/mobile/mobile_shell.dart";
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

const _phone = Size(400, 850);

void main() {
  test("what moves in the guide is never the accent's color", () {
    double hueApart(Color a, Color b) {
      final apart = (HSLColor.fromColor(a).hue - HSLColor.fromColor(b).hue)
          .abs();
      return apart > 180 ? 360 - apart : apart;
    }

    const amber = Color(0xFFFFB23E);
    // The site's violet, an amber skin, an orange one, a green one and gray.
    for (final accent in const [
      Color(0xFF8B5CF6),
      amber,
      Color(0xFFE8751A),
      Color(0xFF2E9E4F),
      Color(0xFF808080),
    ]) {
      final colors = ColorScheme.dark(primary: accent, tertiary: amber);
      final moving = guideMotionColor(colors);
      expect(HSLColor.fromColor(moving).lightness, greaterThan(0.6));
      if (HSLColor.fromColor(accent).saturation >= 0.15) {
        expect(hueApart(moving, accent), greaterThanOrEqualTo(59));
      }
    }
  });

  late MobileShell shell;
  late AppLocalizations text;

  setUp(() async {
    if (Injector.instance.isRegistered<KeyValueStore>()) {
      await Injector.instance.unregister<KeyValueStore>();
    }
    settings = MemoryKeyValueStore();
    Injector.instance.registerSingleton<KeyValueStore>(settings);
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

  void screen(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  /// Starts the app afresh, with what was saved before, brought up to date as
  /// a start does.
  Future<void> launch(WidgetTester tester, {Size size = _phone}) async {
    screen(tester, size);
    await tester.runAsync(
      () => AppInjector.migrateSettings(settings, mobileSettingsMigrations),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      AmpedMobileApp(shell: shell, locale: const Locale("en")),
    );
    await tester.pumpAndSettle();
  }

  final message = find.byKey(const ValueKey("menu-guide-callout"));
  final target = find.byKey(const ValueKey("menu-guide-target"));
  final scrim = find.byKey(const ValueKey("menu-guide-scrim"));
  final menuButton = find.byKey(const ValueKey("main-menu"));
  final menuEntry = find.widgetWithText(ListTile, "Media Library");

  /// The middle of the menu button's picture, on the screen.
  Offset picture(WidgetTester tester) {
    // At (6, 3) of the button, 9 skin pixels square.
    final box = tester.renderObject<RenderBox>(menuButton);
    return box.localToGlobal(const Offset(10.5, 7.5));
  }

  void expectOnButton(WidgetTester tester) {
    final at = tester.getCenter(target);
    expect((at - picture(tester)).distance, lessThan(0.5));
  }

  /// The callout is on the screen and leaves the button uncovered.
  void expectCalloutBeside(WidgetTester tester) {
    final callout = tester.getRect(message);
    final whole = Offset.zero & tester.view.physicalSize;
    expect(whole.contains(callout.topLeft), isTrue);
    expect(whole.contains(callout.bottomRight - const Offset(1, 1)), isTrue);
    expect(callout.contains(picture(tester)), isFalse);
  }

  Future<Set<String>> seen() async => {
    ...?settings.getStringList(MobileMenuGuide.seenStepsKey),
  };

  /// Starts with [saved] settings, as an earlier run left them.
  Future<void> seed(Map<String, Object> saved) async {
    for (final MapEntry(:key, :value) in saved.entries) {
      switch (value) {
        case final bool v:
          await settings.setBool(key, v);
        case final int v:
          await settings.setInt(key, v);
        case final String v:
          await settings.setString(key, v);
        case final List<String> v:
          await settings.setStringList(key, v);
        default:
          throw ArgumentError("$key: ${value.runtimeType}");
      }
    }
  }

  // What is saved for each step; these never change once released.
  const menuId = "f31621a2-22f3-4edf-a40e-4ed303ab5c22";
  const arrangeId = "ca2e2d2c-334a-4d9a-8635-3a8e7ef81b0c";
  const resizeId = "75b3bfcc-3c8f-43b9-9f20-c0fb46a08778";
  const shadeId = "41490323-cc85-4f98-b435-89314696f179";
  const speedId = "0b0c1e56-8f0e-4b0e-9c61-5a9d5f0f6a52";
  const allSteps = {menuId, arrangeId, resizeId, shadeId, speedId};

  /// Null when nothing was saved, true when every step is seen.
  Future<bool?> saved() async {
    final steps = await seen();
    return steps.isEmpty ? null : steps.containsAll(allSteps);
  }

  testWidgets("the first start points at the menu button", (tester) async {
    await launch(tester);
    expect(find.text(text.mobileMenuGuideMessage), findsOneWidget);
    expectOnButton(tester);
    expectCalloutBeside(tester);
    expect(tester.getSize(target).shortestSide, greaterThanOrEqualTo(48));
    expect(await saved(), isNull);
  });

  testWidgets("it comes back until it is dismissed", (tester) async {
    await launch(tester);
    await launch(tester);
    expect(message, findsOneWidget);
  });

  testWidgets("tapping the button opens the menu, and the guide goes on", (
    tester,
  ) async {
    await launch(tester);
    await tester.tapAt(picture(tester));
    await tester.pumpAndSettle();
    expect(menuEntry, findsOneWidget);
    // The rest waits behind the menu.
    expect(message, findsNothing);
    expect(await saved(), isNot(true));

    shell.navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text(text.mobileMenuGuideMove), findsOneWidget);
    expect(find.text(text.mobileMenuGuideMessage), findsNothing);
  });

  for (final (way, close) in <(String, Future<void> Function(WidgetTester))>[
    (
      "its Skip button",
      (tester) => tester.tap(find.text("Skip")),
    ),
    (
      "a tap beside it",
      (tester) => tester.tapAt(const Offset(200, 700)),
    ),
    (
      "Back",
      (tester) async => tester.binding.handlePopRoute(),
    ),
  ]) {
    testWidgets("$way skips it all without the menu, for good", (tester) async {
      await launch(tester);
      await close(tester);
      await tester.pumpAndSettle();
      expect(message, findsNothing);
      expect(scrim, findsNothing);
      expect(menuEntry, findsNothing);
      expect(await saved(), isTrue);
      await launch(tester);
      expect(message, findsNothing);
    });
  }

  testWidgets("nothing under it can be touched", (tester) async {
    await launch(tester);
    // The equalizer's own button on the main window.
    final main = tester.getRect(find.byType(MainWindowView));
    final scale = main.width / 275;
    await tester.tapAt(main.topLeft + const Offset(230, 64) * scale);
    await tester.pumpAndSettle();
    expect(shell.player.eqOpen, isTrue);
    expect(message, findsNothing);
  });

  testWidgets("it waits behind a dialog, and keeps out of its way", (
    tester,
  ) async {
    screen(tester, _phone);
    await tester.pumpWidget(
      AmpedMobileApp(shell: shell, locale: const Locale("en")),
    );
    // Up before the guide knows whether it is due.
    unawaited(
      showDialog<void>(
        context: shell.navigatorKey.currentContext!,
        builder: (_) => const AlertDialog(title: Text("Resume?")),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text("Resume?"), findsOneWidget);
    expect(message, findsNothing);

    // Closing the dialog isn't closing the guide.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text("Resume?"), findsNothing);
    expect(message, findsOneWidget);
    expect(await saved(), isNull);

    // Nor does it stay over one that opens later.
    unawaited(
      showDialog<void>(
        context: shell.navigatorKey.currentContext!,
        builder: (_) => const AlertDialog(title: Text("Recover?")),
      ),
    );
    await tester.pumpAndSettle();
    expect(message, findsNothing);
    shell.navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(message, findsOneWidget);
    expectOnButton(tester);
  });

  testWidgets("it follows the button on other screens and shapes", (
    tester,
  ) async {
    await launch(tester);
    final upright = picture(tester);
    for (final size in const [
      Size(850, 400),
      Size(820, 1180),
      Size(1180, 820),
      _phone,
    ]) {
      screen(tester, size);
      await tester.pumpAndSettle();
      expectOnButton(tester);
      expectCalloutBeside(tester);
    }
    expect(picture(tester), upright);

    shell.toggleShade(SkinWindow.main);
    await tester.pumpAndSettle();
    expectOnButton(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets("it keeps clear of the system's bars", (tester) async {
    tester.view.padding = const FakeViewPadding(left: 59, top: 47);
    await launch(tester);
    expectOnButton(tester);
    final callout = tester.getRect(message);
    expect(callout.left, greaterThanOrEqualTo(59));
    expect(callout.top, greaterThanOrEqualTo(47));
  });

  testWidgets("large text fits a small screen", (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await launch(tester, size: const Size(568, 320));
    final callout = tester.getRect(message);
    expect(callout.top, greaterThanOrEqualTo(0));
    expect(callout.bottom, lessThanOrEqualTo(320));
    expect(tester.takeException(), isNull);
  });

  final spot = find.byKey(const ValueKey("menu-guide-spot"));
  final corner = find.byKey(const ValueKey("menu-guide-corner"));
  final demo = find.byKey(const ValueKey("menu-guide-double-tap"));

  Future<void> choose(WidgetTester tester, String button) async {
    await tester.tap(find.text(button));
    await tester.pumpAndSettle();
  }

  Rect titleOf(WidgetTester tester, SkinWindow window) =>
      tester.getRect(find.byKey(ValueKey("title-${window.name}")));
  Rect playlistCorner(WidgetTester tester) =>
      tester.getRect(find.byKey(const ValueKey("resize-pl")));
  final drag = find.byKey(const ValueKey("menu-guide-drag"));

  /// The mark is drawn a little outside what it is about.
  void expectMarks(WidgetTester tester, Finder mark, Rect about) {
    expect(tester.getRect(mark), rectMoreOrLessEquals(about.inflate(4)));
  }

  /// The callout covers none of what is marked.
  void expectClear(WidgetTester tester) {
    final callout = tester.getRect(message);
    final whole = Offset.zero & tester.view.physicalSize;
    expect(whole.contains(callout.topLeft), isTrue);
    expect(whole.contains(callout.bottomRight - const Offset(1, 1)), isTrue);
    for (final mark in [spot, corner]) {
      if (mark.evaluate().isEmpty) continue;
      expect(callout.overlaps(tester.getRect(mark)), isFalse);
    }
  }

  /// The playlist's title bar, marked and on the screen.
  void expectOnPlaylist(WidgetTester tester) {
    expectMarks(tester, spot, titleOf(tester, SkinWindow.pl));
    expect(corner, findsNothing);
    expectClear(tester);
  }

  /// The playlist's grip, marked, with the drag shown from it upward and
  /// nothing over either.
  void expectOnGrip(WidgetTester tester) {
    expectMarks(tester, corner, playlistCorner(tester));
    expect(spot, findsNothing);
    final area = tester.getRect(drag);
    expect(area.center.dx, moreOrLessEquals(tester.getCenter(corner).dx));
    expect(area.top, lessThan(tester.getRect(corner).top));
    expect(tester.getRect(message).overlaps(area), isFalse);
    expectClear(tester);
  }

  testWidgets("its five steps come in order, then it is done", (tester) async {
    await launch(tester);
    expect(find.text(text.mobileMenuGuideStep(1, 5)), findsOneWidget);
    expect(find.text(text.mobileMenuGuideMessage), findsOneWidget);
    expect(spot, findsNothing);

    await choose(tester, text.mobileMenuGuideNext);
    expect(find.text(text.mobileMenuGuideStep(2, 5)), findsOneWidget);
    expect(find.text(text.mobileMenuGuideMove), findsOneWidget);
    expect(find.text(text.mobileMenuGuideResize), findsNothing);
    expect(target, findsNothing);
    expect(demo, findsNothing);
    expect(drag, findsNothing);
    expectOnPlaylist(tester);

    await choose(tester, text.mobileMenuGuideNext);
    expect(find.text(text.mobileMenuGuideStep(3, 5)), findsOneWidget);
    expect(find.text(text.mobileMenuGuideResize), findsOneWidget);
    expect(find.text(text.mobileMenuGuideMove), findsNothing);
    expect(find.text(text.mobileMenuGuideNoCorner), findsNothing);
    expect(demo, findsNothing);
    expectOnGrip(tester);

    await choose(tester, text.mobileMenuGuideNext);
    expect(find.text(text.mobileMenuGuideStep(4, 5)), findsOneWidget);
    expect(find.text(text.mobileMenuGuideShade), findsOneWidget);
    expect(find.text(text.mobileMenuGuideShaded), findsOneWidget);
    expectMarks(tester, spot, titleOf(tester, SkinWindow.main));
    expect(corner, findsNothing);
    expect(
      (tester.getCenter(demo) - tester.getCenter(spot)).distance,
      lessThan(0.5),
    );
    expectClear(tester);
    expect(await saved(), isNot(true));

    await choose(tester, text.mobileMenuGuideNext);
    expect(find.text(text.mobileMenuGuideStep(5, 5)), findsOneWidget);
    expect(find.text(text.mobileMenuGuideSpeed), findsOneWidget);
    expect(find.text(text.mobileMenuGuideShade), findsNothing);
    expect(find.text(text.mobileMenuGuideNoSpeed), findsNothing);
    expectMarks(tester, spot, tester.getRect(find.byType(SkinSlider).at(1)));
    expect(demo, findsNothing);
    expectClear(tester);
    // The last has nothing left to skip.
    expect(find.text(text.mobileMenuGuideSkip), findsNothing);
    expect(find.text(text.mobileMenuGuideNext), findsNothing);
    expect(await saved(), isNot(true));

    await choose(tester, text.mobileMenuGuideDismiss);
    expect(message, findsNothing);
    expect(scrim, findsNothing);
    expect(await saved(), isTrue);
    await launch(tester);
    expect(message, findsNothing);
  });

  testWidgets("a restart goes on from the step reached", (tester) async {
    await launch(tester);
    for (final shown in [
      text.mobileMenuGuideMove,
      text.mobileMenuGuideResize,
      text.mobileMenuGuideShade,
      text.mobileMenuGuideSpeed,
    ]) {
      await choose(tester, text.mobileMenuGuideNext);
      await launch(tester);
      expect(find.text(shown), findsOneWidget);
    }
  });

  testWidgets("the first guide's progress carries over, once", (tester) async {
    await seed({MobileMenuGuide.legacyStepKey: 2});
    await launch(tester);
    expect(find.text(text.mobileMenuGuideResize), findsOneWidget);
    expect(settings.getStringList(MobileMenuGuide.seenStepsKey), [
      menuId,
      arrangeId,
    ]);
    expect(settings.containsKey(MobileMenuGuide.legacyStepKey), isFalse);
  });

  testWidgets("each step is saved as seen once it is left", (tester) async {
    await launch(tester);
    expect(await seen(), isEmpty);
    await choose(tester, text.mobileMenuGuideNext);
    expect(await seen(), {menuId});
    await choose(tester, text.mobileMenuGuideNext);
    expect(await seen(), {menuId, arrangeId});
  });

  testWidgets("skipping marks the steps after it as seen too", (tester) async {
    await launch(tester);
    await choose(tester, text.mobileMenuGuideNext);
    await choose(tester, text.mobileMenuGuideSkip);
    expect(await seen(), allSteps);
  });

  testWidgets("a step that is new shows by itself", (tester) async {
    // As if the guide had one more step than this one has seen.
    await seed({
      MobileMenuGuide.seenStepsKey: [menuId, arrangeId, resizeId, shadeId],
    });
    await launch(tester);
    expect(find.text(text.mobileMenuGuideStep(1, 1)), findsOneWidget);
    expect(find.text(text.mobileMenuGuideSpeed), findsOneWidget);
    expect(find.text(text.mobileMenuGuideMove), findsNothing);
  });

  testWidgets("it can be shown again from the main menu", (tester) async {
    await seed({
      MobileMenuGuide.seenStepsKey: allSteps.toList(),
    });
    await launch(tester);
    expect(message, findsNothing);

    shell.showMainMenu();
    await tester.pumpAndSettle();
    expect(message, findsNothing);
    await tester.tap(find.text(text.mobileShowFeatureGuide));
    await tester.pumpAndSettle();
    expect(find.text(text.mobileMenuGuideStep(1, 5)), findsOneWidget);
    expect(find.text(text.mobileMenuGuideMessage), findsOneWidget);

    await choose(tester, text.mobileMenuGuideSkip);
    expect(message, findsNothing);
    expect(await saved(), isTrue);
  });

  testWidgets("one who finished the first guide sees only the new step", (
    tester,
  ) async {
    await seed({
      MobileMenuGuide.legacySeenKey: true,
    });
    await launch(tester);
    expect(find.text(text.mobileMenuGuideStep(1, 1)), findsOneWidget);
    expect(find.text(text.mobileMenuGuideSpeed), findsOneWidget);
    expect(find.text(text.mobileMenuGuideMessage), findsNothing);
  });

  testWidgets("one who has seen every step sees none of it", (tester) async {
    await seed({
      MobileMenuGuide.seenStepsKey: allSteps.toList(),
    });
    await launch(tester);
    expect(message, findsNothing);
  });

  for (final reached in [1, 2, 3, 4]) {
    for (final (way, skip) in <(String, Future<void> Function(WidgetTester))>[
      ("a tap beside it", (t) => t.tapAt(const Offset(390, 200))),
      ("Back", (t) async => t.binding.handlePopRoute()),
      if (reached == 1) ("its Skip button", (t) => t.tap(find.text("Skip"))),
    ]) {
      testWidgets("$way skips it at step ${reached + 1}, for good", (
        tester,
      ) async {
        await seed({
          MobileMenuGuide.legacyStepKey: reached,
        });
        await launch(tester);
        expect(message, findsOneWidget);
        await skip(tester);
        await tester.pumpAndSettle();
        expect(message, findsNothing);
        expect(scrim, findsNothing);
        expect(await saved(), isTrue);
        await launch(tester);
        expect(message, findsNothing);
      });
    }
  }

  testWidgets("trying what is shown on the spot doesn't skip it", (
    tester,
  ) async {
    await launch(tester);
    for (final mark in [spot, corner]) {
      await choose(tester, text.mobileMenuGuideNext);
      await tester.tap(mark);
      await tester.pumpAndSettle();
      expect(message, findsOneWidget);
    }
    await choose(tester, text.mobileMenuGuideNext);
    await tester.tap(spot);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(spot);
    await tester.pumpAndSettle();
    expect(message, findsOneWidget);
    expect(shell.player.windowShade, isFalse);
  });

  for (final (how, hide, show)
      in <(String, void Function(MobileShell), void Function(MobileShell))>[
        (
          "closed",
          (shell) => shell.setOpen(SkinWindow.pl, false),
          (shell) => shell.setOpen(SkinWindow.pl, true),
        ),
        (
          "shaded",
          (shell) => shell.toggleShade(SkinWindow.pl),
          (shell) => shell.toggleShade(SkinWindow.pl),
        ),
      ]) {
    testWidgets("a $how playlist leaves no grip, and the guide says why", (
      tester,
    ) async {
      await seed({
        MobileMenuGuide.legacyStepKey: 2,
      });
      hide(shell);
      await launch(tester);
      expect(find.text(text.mobileMenuGuideResize), findsOneWidget);
      expect(find.text(text.mobileMenuGuideNoCorner), findsOneWidget);
      expectMarks(tester, spot, titleOf(tester, SkinWindow.main));
      expect(corner, findsNothing);
      expect(drag, findsNothing);
      expectClear(tester);

      show(shell);
      await tester.pumpAndSettle();
      expect(find.text(text.mobileMenuGuideNoCorner), findsNothing);
      expectOnGrip(tester);
    });
  }

  testWidgets("without the playlist's grip, it points at the visualizer's", (
    tester,
  ) async {
    await seed({MobileMenuGuide.legacyStepKey: 2});
    shell
      ..setOpen(SkinWindow.pl, false)
      ..setOpen(SkinWindow.vis, true);
    await launch(tester);
    expect(find.text(text.mobileMenuGuideNoCorner), findsNothing);
    final vis = tester.getRect(find.byKey(const ValueKey("window-vis")));
    final mark = tester.getRect(corner);
    expect(mark.right, moreOrLessEquals(vis.right + 4));
    expect(mark.bottom, moreOrLessEquals(vis.bottom + 4));
    expect(mark.width, lessThan(vis.width / 4));
    expectClear(tester);
  });

  testWidgets("it scrolls to a playlist moved off the screen", (tester) async {
    await seed({MobileMenuGuide.legacyStepKey: 1});
    shell
      ..setOpen(SkinWindow.library, true)
      ..setOpen(SkinWindow.albumArt, true)
      ..windows.arrange([
        [
          SkinWindow.main,
          SkinWindow.albumArt,
          SkinWindow.library,
          SkinWindow.pl,
        ],
      ]);
    await launch(tester);
    expect(titleOf(tester, SkinWindow.main).bottom, lessThan(0));
    expectOnPlaylist(tester);
    await choose(tester, text.mobileMenuGuideNext);
    expectOnGrip(tester);

    // And back up to the main window for the last step.
    await choose(tester, text.mobileMenuGuideNext);
    expectMarks(tester, spot, titleOf(tester, SkinWindow.main));
    expect(titleOf(tester, SkinWindow.main).top, greaterThanOrEqualTo(0));
  });

  testWidgets("its marks follow other screens and orders", (tester) async {
    await seed({MobileMenuGuide.legacyStepKey: 1});
    await launch(tester);
    for (final size in const [
      Size(850, 400),
      Size(820, 1180),
      Size(1180, 820),
      _phone,
    ]) {
      screen(tester, size);
      await tester.pumpAndSettle();
      expectOnPlaylist(tester);
    }
    shell.windows.arrange([
      [SkinWindow.main, SkinWindow.pl, SkinWindow.eq],
    ]);
    await tester.pumpAndSettle();
    expectOnPlaylist(tester);

    await choose(tester, text.mobileMenuGuideNext);
    for (final size in const [
      Size(850, 400),
      Size(820, 1180),
      Size(1180, 820),
      _phone,
    ]) {
      screen(tester, size);
      await tester.pumpAndSettle();
      expectOnGrip(tester);
    }

    await choose(tester, text.mobileMenuGuideNext);
    for (final size in const [Size(1180, 820), _phone]) {
      screen(tester, size);
      await tester.pumpAndSettle();
      expectMarks(tester, spot, titleOf(tester, SkinWindow.main));
      expectClear(tester);
    }
    shell.toggleShade(SkinWindow.main);
    await tester.pumpAndSettle();
    expectMarks(tester, spot, titleOf(tester, SkinWindow.main));
    expect(tester.takeException(), isNull);
  });

  testWidgets("each step is read out, with its buttons", (tester) async {
    final semantics = tester.ensureSemantics();
    await seed({MobileMenuGuide.legacyStepKey: 1});
    await launch(tester);
    for (final read in [
      [text.mobileMenuGuideMove],
      [text.mobileMenuGuideResize],
      [text.mobileMenuGuideShade, text.mobileMenuGuideShaded],
      [text.mobileMenuGuideSpeed],
    ]) {
      for (final line in read) {
        expect(find.semantics.byLabel(RegExp(RegExp.escape(line))), findsOne);
      }
      // The menu button's own wrapper is only the first step's.
      expect(find.semantics.byLabel(text.mobileMainMenuButton), findsNothing);
      if (read.first != text.mobileMenuGuideSpeed) {
        tester.semantics.tap(
          find.semantics.byLabel(text.mobileMenuGuideNext),
        );
        await tester.pumpAndSettle();
      }
    }
    tester.semantics.tap(find.semantics.byLabel(text.mobileMenuGuideDismiss));
    await tester.pumpAndSettle();
    expect(await saved(), isTrue);
    semantics.dispose();
  });

  testWidgets("the double tap is shown a few times, then rests", (
    tester,
  ) async {
    await seed({MobileMenuGuide.legacyStepKey: 3});
    // Settling at all is what shows that it ends.
    await launch(tester);
    expect(demo, findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets("without animations, the double tap stands still", (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await seed({MobileMenuGuide.legacyStepKey: 3});
    await launch(tester);
    expect(demo, findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets("the drag is shown a few times, then rests", (tester) async {
    await seed({MobileMenuGuide.legacyStepKey: 2});
    await launch(tester);
    expect(drag, findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets("what it says about shading is true", (tester) async {
    await seed({
      MobileMenuGuide.seenStepsKey: allSteps.toList(),
    });
    await launch(tester);
    Future<void> doubleTap(Offset at) async {
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(at);
      await tester.pumpAndSettle();
    }

    for (final window in [SkinWindow.main, SkinWindow.eq, SkinWindow.pl]) {
      await doubleTap(titleOf(tester, window).center);
      expect(
        shell.baseSize(window).height,
        SkinWindow.shadeHeight,
        reason: window.name,
      );
      // Near the left end of the shaded bar.
      await doubleTap(
        titleOf(tester, window).centerLeft + const Offset(8, 0),
      );
      expect(
        shell.baseSize(window).height,
        greaterThan(SkinWindow.shadeHeight),
        reason: window.name,
      );
    }
  });

  /// The guide over a main window in a list, as one that can be moved down
  /// and scrolled would be.
  Future<ScrollController> pumpScrolling(
    WidgetTester tester, {
    double above = 100,
    double offset = 0,
  }) async {
    screen(tester, _phone);
    final scroll = ScrollController(initialScrollOffset: offset);
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MobileMenuGuide(
          onOpenMenu: () {},
          child: Scaffold(
            body: SingleChildScrollView(
              controller: scroll,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: above),
                  const SizedBox(width: 20),
                  Padding(
                    padding: const EdgeInsets.only(left: 40),
                    child: ClassicHandheld(
                      child: SkinButtonScope(
                        child: SizedBox(
                          width: 275,
                          height: 116,
                          child: MainWindowView(host: shell),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 1500),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return scroll;
  }

  testWidgets("it follows a main window that moved down and scrolls", (
    tester,
  ) async {
    final scroll = await pumpScrolling(tester, above: 700);
    expectOnButton(tester);
    // Too near the bottom for the words to go under it.
    expect(tester.getRect(message).bottom, lessThan(picture(tester).dy));

    scroll.jumpTo(500);
    await tester.pumpAndSettle();
    expectOnButton(tester);
    expect(tester.getRect(message).top, greaterThan(picture(tester).dy));
  });

  testWidgets("it scrolls a main window that is out of sight into it", (
    tester,
  ) async {
    final scroll = await pumpScrolling(tester, offset: 900);
    expect(scroll.offset, lessThan(900));
    expect(message, findsOneWidget);
    expectOnButton(tester);
  });

  testWidgets("without a button to point at, it blocks nothing", (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MobileMenuGuide(
          onOpenMenu: () {},
          child: TextButton(
            onPressed: () => taps++,
            child: const Text("under"),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(message, findsNothing);
    await tester.tap(find.text("under"));
    expect(taps, 1);
    expect(await saved(), isNull);
  });

  testWidgets("a screen reader can read it, open the menu and close it", (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await launch(tester);
    expect(find.bySemanticsLabel(text.mobileMenuGuideTitle), findsOneWidget);
    // The step and what it says are read as one.
    expect(
      find.semantics.byLabel(
        "${text.mobileMenuGuideStep(1, 5)}\n${text.mobileMenuGuideMessage}",
      ),
      findsOne,
    );
    for (final label in [
      text.mobileMenuGuideSkip,
      text.mobileMenuGuideNext,
    ]) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        isSemantics(isButton: true, hasTapAction: true),
      );
    }
    // Only the guide's: the button under it is kept from the reader. The
    // semantics tree is searched, as a widget can hold on to a dropped node.
    final button = find.semantics.byLabel(text.mobileMainMenuButton);
    expect(button, findsOne);
    expect(
      button.evaluate().single,
      isSemantics(isButton: true, hasTapAction: true),
    );
    tester.semantics.tap(button);
    await tester.pumpAndSettle();
    expect(menuEntry, findsOneWidget);
    expect(await seen(), {menuId});
    semantics.dispose();
  });

  testWidgets("a screen reader finds the menu button once the guide is gone", (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await seed({
      MobileMenuGuide.seenStepsKey: allSteps.toList(),
    });
    await launch(tester);
    for (final shaded in [false, true]) {
      if (shaded) {
        shell.toggleShade(SkinWindow.main);
        await tester.pumpAndSettle();
      }
      final button = find.bySemanticsLabel(text.mobileMainMenuButton);
      expect(
        tester.getSemantics(button),
        isSemantics(isButton: true, hasTapAction: true),
      );
      tester.semantics.tap(
        find.semantics.byLabel(text.mobileMainMenuButton),
      );
      await tester.pumpAndSettle();
      expect(menuEntry, findsOneWidget);
      shell.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
    }
    semantics.dispose();
  });
}
