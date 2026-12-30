import "package:amped/src/app/modern_host.dart";
import "package:amped/src/app/shell_classic_host.dart";
import "package:amped/src/app/window_hosts.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

import "vis_test_host.dart";

class _FakeClassicHost implements ShellClassicHost {
  int aboutShown = 0;

  @override
  void showAbout() => aboutShown++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Only what running the skin's actions reads.
class _FakeShell implements ModernShell {
  _FakeShell({PlayerState? player})
    : player =
          player ??
          PlayerAssembly.create(
            store: MemoryKeyValueStore(),
            engine: AudioEngine(),
          );

  @override
  final _FakeClassicHost classic = _FakeClassicHost();

  @override
  final PlayerState player;

  @override
  final Skin skin = _FakeSkin();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Records the transport calls a skin's buttons make, without playing.
class _SpyPlayer extends PlayerState {
  _SpyPlayer()
    : super(
        PlayerAssembly.parts(
          store: MemoryKeyValueStore(),
          engine: AudioEngine(),
        ),
      );

  final List<String> calls = [];

  @override
  void prev() => calls.add("prev");

  @override
  void next() => calls.add("next");

  @override
  void seekBy(Duration delta) => calls.add("seekBy ${delta.inSeconds}");
}

/// Not a modern skin, so no container of its own is looked up.
final class _FakeSkin extends Skin {
  _FakeSkin() : super(const SkinInfo(name: "Fake"));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("Amped Modern's logo opens the About dialog", () {
    final shell = _FakeShell();
    ShellWasabiHost(shell).runAction(
      const WasabiAction(
        "TOGGLE",
        "guid:{D6201408-476A-4308-BF1B-7BACA1124B12}",
        container: "main",
      ),
    );
    expect(shell.classic.aboutShown, 1);
  });

  test("an unknown action is logged without what the skin gave it", () async {
    final log = MemoryInterface(now: DateTime.now);
    await Arcane.logger.registerInterface(log);
    addTearDown(Arcane.logger.reset);
    // A script can set a button's `param` to the playing title.
    ShellWasabiHost(_FakeShell()).runAction(
      const WasabiAction("NOWPLAYING_SHARE", "Secret Song", container: "main"),
    );
    expect(log.text, contains("NOWPLAYING_SHARE"));
    expect(log.text, isNot(contains("Secret Song")));
  });

  test("Wasabi 5 playlist buttons open the classic playlist menus", () {
    expect(ShellWasabiHost.playlistMenuFor("PE_ADD"), ClassicMenu.playlistAdd);
    expect(
      ShellWasabiHost.playlistMenuFor("PE_REM"),
      ClassicMenu.playlistRemove,
    );
    expect(
      ShellWasabiHost.playlistMenuFor("PE_SEL"),
      ClassicMenu.playlistSelect,
    );
    expect(
      ShellWasabiHost.playlistMenuFor("PE_MISC"),
      ClassicMenu.playlistMisc,
    );
    expect(
      ShellWasabiHost.playlistMenuFor("PE_LIST"),
      ClassicMenu.playlistList,
    );
    expect(ShellWasabiHost.playlistMenuFor("PLAY"), isNull);
  });

  test("the visualization stays shown in the skin while fullscreen", () {
    final vis = TestVisHost(
      PlayerAssembly.create(
        store: MemoryKeyValueStore(),
        engine: AudioEngine(),
      ),
    )..start();
    expect(ShellWasabiHost.visComponentVisible(vis), isTrue);
    vis.setFullscreen(true);
    expect(ShellWasabiHost.visComponentVisible(vis), isTrue);
    vis.setFullscreen(false);
    expect(ShellWasabiHost.visComponentVisible(vis), isTrue);
    vis.stop();
    expect(ShellWasabiHost.visComponentVisible(vis), isFalse);
    vis.dispose();
  });

  test("stopping while fullscreen leaves fullscreen", () {
    final vis = TestVisHost(
      PlayerAssembly.create(
        store: MemoryKeyValueStore(),
        engine: AudioEngine(),
      ),
    )..start();
    vis.setFullscreen(true);
    vis.stop();
    expect(vis.fullscreen, isFalse);
    vis.dispose();
  });

  testWidgets("a double click on Previous skips back instead of changing "
      "the track", (tester) async {
    final player = _SpyPlayer();
    final host = ShellWasabiHost(_FakeShell(player: player));
    const prev = WasabiAction("PREV", "", container: "main");
    host.runAction(prev);
    host.runAction(prev);
    await tester.pump(const Duration(milliseconds: 300));
    expect(player.calls, ["seekBy -15"]);
  });

  testWidgets("a double click on Next skips forward instead of changing "
      "the track", (tester) async {
    final player = _SpyPlayer();
    final host = ShellWasabiHost(_FakeShell(player: player));
    const next = WasabiAction("NEXT", "", container: "main");
    host.runAction(next);
    host.runAction(next);
    await tester.pump(const Duration(milliseconds: 300));
    expect(player.calls, ["seekBy 15"]);
  });

  testWidgets("a lone click changes the track after the double click "
      "window", (tester) async {
    final player = _SpyPlayer();
    final host = ShellWasabiHost(_FakeShell(player: player));
    host.runAction(const WasabiAction("PREV", "", container: "main"));
    await tester.pump(const Duration(milliseconds: 100));
    expect(player.calls, isEmpty);
    await tester.pump(const Duration(milliseconds: 200));
    expect(player.calls, ["prev"]);
  });

  testWidgets("clicks further apart than the double click window each "
      "change the track", (tester) async {
    final player = _SpyPlayer();
    final host = ShellWasabiHost(_FakeShell(player: player));
    const prev = WasabiAction("PREV", "", container: "main");
    host.runAction(prev);
    await tester.pump(const Duration(milliseconds: 300));
    host.runAction(prev);
    await tester.pump(const Duration(milliseconds: 300));
    expect(player.calls, ["prev", "prev"]);
  });

  testWidgets("Previous and Next within one window each act on their own "
      "button", (tester) async {
    final player = _SpyPlayer();
    final host = ShellWasabiHost(_FakeShell(player: player));
    host.runAction(const WasabiAction("PREV", "", container: "main"));
    host.runAction(const WasabiAction("NEXT", "", container: "main"));
    await tester.pump(const Duration(milliseconds: 300));
    expect(player.calls, ["prev", "next"]);
  });
}
