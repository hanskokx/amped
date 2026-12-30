import "package:amped/src/mobile/cast_dimmer.dart";
import "package:amped/src/mobile/device_bridge.dart";
import "package:amped/src/player/album_art.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

class _Bridge extends Fake implements DeviceBridge {
  final List<bool> dims = [];

  @override
  Future<void> setScreenDim(bool dim) async => dims.add(dim);
}

void main() {
  late _Bridge bridge;
  late ValueNotifier<bool> casting;
  late int presses;
  late PlayerState player;

  setUp(() {
    bridge = _Bridge();
    casting = ValueNotifier(true);
    presses = 0;
    player = PlayerAssembly.create(store: MemoryKeyValueStore());
  });

  Future<void> start(WidgetTester tester) async {
    final art = NowPlayingArt(player, read: (_) async => null);
    addTearDown(art.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => CastDimmer(
          casting: casting,
          player: player,
          art: art,
          bridge: bridge,
          child: child!,
        ),
        home: Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => presses++,
              child: const Text("Press"),
            ),
          ),
        ),
      ),
    );
  }

  final cover = find.byKey(CastDimmer.coverKey);

  Future<void> wait(WidgetTester tester, int seconds) async {
    await tester.pump(Duration(seconds: seconds));
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets("dims to the cover after 30 seconds without a touch", (
    tester,
  ) async {
    await start(tester);

    await wait(tester, 20);
    expect(cover, findsNothing);
    await tester.tap(find.text("Press"));
    await wait(tester, 20);
    expect(cover, findsNothing);
    await wait(tester, 10);

    expect(cover, findsOneWidget);
    expect(bridge.dims, [true]);
  });

  testWidgets("a tap brings the app back and presses nothing", (tester) async {
    await start(tester);
    await wait(tester, 30);

    await tester.tapAt(tester.getCenter(find.text("Press")));
    await wait(tester, 1);

    expect(cover, findsNothing);
    expect(presses, 0);
    expect(bridge.dims, [true, false]);
    await wait(tester, 30);
    expect(cover, findsOneWidget);
  });

  testWidgets("with no cast it never dims, and one ending undims", (
    tester,
  ) async {
    casting.value = false;
    await start(tester);
    await wait(tester, 60);
    expect(cover, findsNothing);

    casting.value = true;
    await wait(tester, 30);
    expect(cover, findsOneWidget);
    casting.value = false;
    await wait(tester, 1);

    expect(cover, findsNothing);
    expect(bridge.dims, [true, false]);
  });

  testWidgets("leaving the app gives the brightness back", (tester) async {
    await start(tester);
    await wait(tester, 30);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await wait(tester, 60);
    expect(cover, findsNothing);
    expect(bridge.dims, [true, false]);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await wait(tester, 30);
    expect(cover, findsOneWidget);
  });

  testWidgets("the artist and title are under the cover, as they change", (
    tester,
  ) async {
    await tester.runAsync(
      () => player.playlist.add(["/none/One.mp3", "/none/Two.mp3"]),
    );
    player.playlist.entries.first
      ..trackTitle = "First song"
      ..artist = "Somebody";
    player.playlist.setCurrent(0);
    await start(tester);
    await wait(tester, 30);

    expect(find.text("First song"), findsOneWidget);
    expect(find.text("Somebody"), findsOneWidget);
    expect(
      tester.getTopLeft(find.text("First song")).dy,
      greaterThanOrEqualTo(
        tester.getBottomLeft(find.byType(Image).last).dy,
      ),
    );

    player.playlist.setCurrent(1);
    await tester.pump();

    expect(find.text("Two"), findsOneWidget);
    expect(find.text("Somebody"), findsNothing);
  });

  testWidgets("it stays lit while the keyboard is up", (tester) async {
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    addTearDown(tester.view.reset);
    await start(tester);

    await wait(tester, 90);

    expect(cover, findsNothing);
  });
}
