import "package:amped/src/app/modern_video.dart";
import "package:amped/src/app/vis_controller.dart";
import "package:amped/src/app/window_openness.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

final class _Classic extends Skin {
  _Classic() : super(const SkinInfo(name: "Classic"));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Video implements ModernVideo {
  @override
  bool windowShows = true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Vis implements VisController {
  @override
  bool isOpen = false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Notifications implements NotificationsBloc {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PlayerState player;
  late _Video video;
  late _Vis vis;
  late List<String> calls;
  late WindowOpenness openness;
  late KeyValueStore settings;

  setUp(() {
    settings = MemoryKeyValueStore();
    player = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: AudioEngine(),
    );
    video = _Video();
    vis = _Vis();
    calls = [];
    final skin = _Classic();
    openness = WindowOpenness(
      store: settings,
      player: player,
      modernVideo: video,
      visualization: vis,
      notifications: _Notifications(),
      skin: () => skin,
      scripts: () => null,
      playerChanged: () => calls.add("player changed"),
      menusChanged: () => calls.add("menus changed"),
    );
  });

  test("the main window is open, and a classic skin embeds nothing", () {
    expect(openness.isOpen(SkinWindow.main), isTrue);
    expect(openness.mainIsCompanion, isFalse);
    expect(openness.skinShowsEq, isFalse);
    for (final window in SkinWindow.values) {
      expect(openness.skinEmbeds(window), isFalse, reason: window.name);
    }
  });

  test("the equalizer, the playlist and the library open and close", () {
    for (final window in [SkinWindow.eq, SkinWindow.pl, SkinWindow.library]) {
      expect(openness.isOpen(window), isFalse, reason: window.name);

      openness.setOpen(window, true);
      expect(openness.isOpen(window), isTrue, reason: window.name);
      expect(openness.hasOpenWindow(window), isTrue, reason: window.name);

      openness.setOpen(window, false);
      expect(openness.isOpen(window), isFalse, reason: window.name);
    }
  });

  test("the video and the visualization are open where their owners say", () {
    expect(openness.isOpen(SkinWindow.video), isTrue);
    video.windowShows = false;
    expect(openness.isOpen(SkinWindow.video), isFalse);

    expect(openness.isOpen(SkinWindow.vis), isFalse);
    vis.isOpen = true;
    expect(openness.isOpen(SkinWindow.vis), isTrue);
  });

  test("a classic skin has no thinger and no extra windows", () {
    expect(openness.isOpen(SkinWindow.thinger), isFalse);
    expect(openness.isOpen(SkinWindow.values.last), isFalse);
  });

  test("with no scripts the equalizer follow changes nothing", () {
    openness.followSkinEq();

    expect(calls, isEmpty);
  });
}
