import "package:amped/src/app/modern_video.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

class _Scripts extends Fake implements WasabiScriptRuntime {
  bool takesVideo = false;
  final List<bool> asked = [];

  @override
  bool cancelsComponent(String guid, {required bool goingVisible}) {
    asked.add(goingVisible);
    return takesVideo;
  }
}

void main() {
  late PlayerState player;
  late _Scripts scripts;
  WasabiScriptRuntime? runtime;
  var changed = 0;
  var slotShown = 0;
  late ModernVideo video;

  setUp(() {
    player = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: AudioEngine(),
    );
    scripts = _Scripts();
    runtime = scripts;
    changed = 0;
    slotShown = 0;
    video = ModernVideo(
      player: player,
      scripts: () => runtime,
      changed: () => changed++,
      slotShown: () => slotShown++,
    )..follow();
  });

  test("the window shows the video when nothing else does", () {
    player.setVideoOpen(true);
    video.follow();
    expect(video.shown, isTrue);
    expect(video.windowShows, isTrue);
    expect(video.inSlot, isFalse);
  });

  test("the scripts may take the video over when its window opens", () {
    scripts.takesVideo = true;
    player.setVideoOpen(true);
    video.follow();
    expect(scripts.asked, [true]);
    expect(video.windowShows, isFalse);
    // Nothing changed, nothing asked again.
    video.follow();
    expect(scripts.asked, [true]);
    video.scriptsStopped();
    expect(video.windowShows, isTrue);
  });

  test("without scripts, the video stays in its window", () {
    runtime = null;
    player.setVideoOpen(true);
    video.follow();
    expect(video.windowShows, isTrue);
  });

  test("a slot takes the video, and gives it back when it goes", () {
    player.setVideoOpen(true);
    video.attachSlot();
    expect(video.inSlot, isTrue);
    expect(video.windowShows, isFalse);
    expect((changed, slotShown), (1, 1));

    video.detachSlot();
    expect(video.inSlot, isFalse);
    expect(player.videoOpen, isFalse);
    expect(changed, 2);
  });

  test("detaching with no slot does nothing", () {
    video.detachSlot();
    expect(changed, 0);
  });

  test("a slot going away leaves the window the scripts asked for", () {
    player.setVideoOpen(true);
    video.attachSlot();
    video.showComponent();
    video.detachSlot();
    expect(player.videoOpen, isTrue);
    expect(video.windowShows, isTrue);
  });

  test("showing the component opens the window when it is closed", () {
    video.showComponent();
    expect(player.videoOpen, isTrue);
    video.showComponent();
    expect(changed, 1);
  });

  test("hiding the component leaves the video to the skin", () {
    player.setVideoOpen(true);
    video.hideComponent();
    expect(video.windowShows, isFalse);
    expect(changed, 1);
  });

  test("a new skin's slot is not ended by the old skin's going", () {
    player.setVideoOpen(true);
    video.attachSlot();
    video.skinChanging();
    video.detachSlot();
    expect(player.videoOpen, isTrue);
    video.skinChanged();
    expect(video.windowShows, isTrue);
  });

  test("changing skin with no slot keeps nothing", () {
    video.skinChanging();
    video.attachSlot();
    video.detachSlot();
    expect(player.videoOpen, isFalse);
  });
}
