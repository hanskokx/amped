import "dart:async";

import "package:amped/src/library/library_source_manager.dart";
import "package:amped/src/library/media_library.dart";
import "package:amped/src/mobile/mobile_app.dart";
import "package:amped/src/mobile/mobile_menu_guide.dart";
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

const _phone = Size(400, 850);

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

  void screen(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  /// Starts the app afresh, with what was saved before.
  Future<void> launch(WidgetTester tester, {Size size = _phone}) async {
    screen(tester, size);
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

  Future<bool?> saved() async =>
      (await SharedPreferences.getInstance()).getBool(
        MobileMenuGuide.seenKey,
      );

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

  testWidgets("tapping the button opens the menu, for good", (tester) async {
    await launch(tester);
    await tester.tapAt(picture(tester));
    await tester.pumpAndSettle();
    expect(menuEntry, findsOneWidget);
    expect(message, findsNothing);
    expect(await saved(), isTrue);

    // Closing the menu doesn't bring the guide back, nor does a restart.
    shell.navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(message, findsNothing);
    await launch(tester);
    expect(message, findsNothing);
    // The button itself works.
    await tester.tap(menuButton);
    await tester.pumpAndSettle();
    expect(menuEntry, findsOneWidget);
  });

  for (final (way, close) in <(String, Future<void> Function(WidgetTester))>[
    (
      "its button",
      (tester) => tester.tap(find.text("Got it")),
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
    testWidgets("$way closes it without the menu, for good", (tester) async {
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
    expect(find.bySemanticsLabel(text.mobileMenuGuideMessage), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel(text.mobileMenuGuideDismiss)),
      isSemantics(isButton: true, hasTapAction: true),
    );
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
    expect(await saved(), isTrue);
    semantics.dispose();
  });

  testWidgets("a screen reader finds the menu button once the guide is gone", (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    SharedPreferences.setMockInitialValues({MobileMenuGuide.seenKey: true});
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
