import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

/// Only what the playlist editor asks while building and under a finger.
class _FakeHost extends ChangeNotifier implements ClassicHost {
  _FakeHost(this.skin, this.player);

  @override
  final ClassicSkinData skin;

  @override
  final PlayerState player;

  final List<ClassicMenu> menus = [];
  int filesOpened = 0;

  @override
  Future<void> openFiles() async => filesOpened++;

  @override
  PlaylistNavigator? playlistNavigator;

  @override
  Size baseSize(SkinWindow window) => const Size(275, 232);

  @override
  void showMenu(ClassicMenu menu, Offset? position) => menus.add(menu);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeHost host;

  setUp(() async {
    final skin = await loadBaseSkin();
    host = _FakeHost(
      skin,
      PlayerAssembly.create(
        store: MemoryKeyValueStore(),
        engine: AudioEngine(),
      ),
    );
    await host.player.playlist.add([
      for (var i = 0; i < 60; i++) "http://$i.example/",
    ]);
  });

  Future<void> pumpPlaylist(WidgetTester tester) => tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: ClassicHandheld(
        child: SkinButtonScope(
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 275,
              height: 232,
              child: ListenableBuilder(
                listenable: host.player,
                builder: (context, _) => PlWindow(host: host),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  final list = find.byKey(const ValueKey("playlist-touch-list"));

  /// The middle of the [row]th row on screen.
  Offset rowAt(WidgetTester tester, int row) =>
      tester.getTopLeft(list) + Offset(100, 2 + 13.0 * row + 6);

  testWidgets("a tap selects, and scrolling selects nothing", (tester) async {
    await pumpPlaylist(tester);
    await tester.tapAt(rowAt(tester, 2));
    await tester.pump();
    expect(host.player.playlist.selected, {2});

    await tester.timedDrag(
      list,
      const Offset(0, -130),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(host.player.playlist.selected, {2});

    // The rows moved up under the finger: the top one is a later track.
    await tester.tapAt(rowAt(tester, 0));
    await tester.pump();
    expect(host.player.playlist.selected.single, greaterThan(5));
  });

  testWidgets("a long press selects the row and starts selection mode", (
    tester,
  ) async {
    await pumpPlaylist(tester);
    await tester.longPressAt(rowAt(tester, 3));
    await tester.pump();
    expect(host.player.playlist.selected, {3});
    expect(host.menus, isEmpty);

    // In the mode, taps add to the selection and take from it.
    await tester.tapAt(rowAt(tester, 5));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(rowAt(tester, 1));
    await tester.pump(const Duration(milliseconds: 400));
    expect(host.player.playlist.selected, {1, 3, 5});
    await tester.tapAt(rowAt(tester, 5));
    await tester.pump();
    expect(host.player.playlist.selected, {1, 3});
  });

  testWidgets("a long press on a picked row opens the menu for them", (
    tester,
  ) async {
    await pumpPlaylist(tester);
    await tester.longPressAt(rowAt(tester, 3));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.longPressAt(rowAt(tester, 3));
    await tester.pump();
    expect(host.player.playlist.selected, {3});
    expect(host.menus, [ClassicMenu.playlistContext]);
  });

  testWidgets("unpicking the last row ends selection mode", (tester) async {
    await pumpPlaylist(tester);
    await tester.longPressAt(rowAt(tester, 3));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(rowAt(tester, 3));
    await tester.pump(const Duration(milliseconds: 400));
    expect(host.player.playlist.selected, isEmpty);
    // Out of the mode, a tap picks one row alone.
    await tester.tapAt(rowAt(tester, 1));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(rowAt(tester, 2));
    await tester.pump();
    expect(host.player.playlist.selected, {2});
  });

  testWidgets("selection mode ends when the selection is cleared outside", (
    tester,
  ) async {
    await pumpPlaylist(tester);
    await tester.longPressAt(rowAt(tester, 3));
    await tester.pump(const Duration(milliseconds: 400));
    host.player.playlist.selectNone();
    await tester.pump();
    await tester.tapAt(rowAt(tester, 1));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(rowAt(tester, 2));
    await tester.pump();
    expect(host.player.playlist.selected, {2});
  });

  testWidgets("a tap below the tracks unpicks nothing", (tester) async {
    await tester.runAsync(() async => host.player.playlist.clear());
    await tester.runAsync(
      () => host.player.playlist.add(["http://a.example/"]),
    );
    await pumpPlaylist(tester);
    await tester.tapAt(rowAt(tester, 0));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(rowAt(tester, 6));
    await tester.pump(const Duration(milliseconds: 400));
    expect(host.player.playlist.selected, {0});

    // Nor in selection mode.
    await tester.longPressAt(rowAt(tester, 0));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(rowAt(tester, 6));
    await tester.pump();
    expect(host.player.playlist.selected, {0});
  });

  testWidgets("the little eject button opens files", (tester) async {
    await pumpPlaylist(tester);
    // `do_mb`: 8 px high, 15 up from the bottom, the sixth from 45 px in.
    await tester.tapAt(
      tester.getTopLeft(find.byType(PlWindow)) +
          const Offset(275 - 144 + 49, 232 - 11),
    );
    await tester.pump();
    expect(host.filesOpened, 1);
  });
}
