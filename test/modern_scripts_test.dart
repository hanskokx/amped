import "package:amped/src/app/modern_host.dart";
import "package:amped/src/app/modern_scripts.dart";
import "package:amped/src/app/modern_video.dart";
import "package:amped/src/app/vis_controller.dart";
import "package:amped/src/app/window_geometry.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

final class _Classic extends Skin {
  _Classic() : super(const SkinInfo(name: "Classic"));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Skins implements SkinManager {
  final Skin classic = _Classic();

  @override
  Skin get current => classic;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Video implements ModernVideo {
  final List<String> calls = [];

  @override
  bool shown = false;

  @override
  void skinChanging() => calls.add("changing");

  @override
  void skinChanged() => calls.add("changed");

  @override
  void scriptsStopped() => calls.add("stopped");

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Vis implements VisHost {
  @override
  bool isRunning = false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Controller implements VisController {
  final List<String> calls = [];

  @override
  void skinChanging() => calls.add("changing");

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Host implements ShellWasabiHost {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Geometry implements WindowGeometry {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PlayerState player;
  late _Video video;
  late _Vis vis;
  late _Controller controller;
  late List<String> calls;
  late ModernScripts scripts;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    player = PlayerState(store: MemoryKeyValueStore(), engine: AudioEngine());
    video = _Video();
    vis = _Vis();
    controller = _Controller();
    calls = [];
    scripts = ModernScripts(
      skins: _Skins(),
      player: player,
      vis: vis,
      host: _Host(),
      modernVideo: video,
      visualization: controller,
      geometry: _Geometry(),
      scriptsChanged: () => calls.add("scripts changed"),
      followSkinEq: () => calls.add("follow eq"),
      playerChanged: () => calls.add("player changed"),
      changed: () => calls.add("changed"),
      stopped: () => calls.add("stopped"),
    );
  });

  test("a classic skin has no scripts running", () async {
    await scripts.start();

    expect(scripts.runtime, isNull);
  });

  test("a classic skin that comes up puts the video in its window", () async {
    await scripts.start(video: true);

    expect(video.calls, ["stopped", "changed"]);
    expect(player.videoOpen, isTrue);
  });

  test("stopping tells the video and the app, and leaves no scripts", () {
    scripts.stop();

    expect(scripts.runtime, isNull);
    expect(video.calls, ["stopped"]);
    expect(calls, ["stopped"]);
  });

  test("the same skin again does not move the video or the visualizer", () {
    video.shown = true;
    vis.isRunning = true;

    scripts.skinChanged();

    expect(video.calls, isEmpty);
    expect(controller.calls, isEmpty);
  });
}
