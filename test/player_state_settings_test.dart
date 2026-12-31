import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped/src/player/window_layout_state.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

/// An engine that makes no sound and records the equalizer it is given.
class _QuietEngine extends AudioEngine {
  final List<({bool enabled, int preamp, List<int> bands})> eqs = [];

  @override
  void setEqualizer({
    required bool enabled,
    required int preamp,
    required List<int> bands,
  }) => eqs.add((enabled: enabled, preamp: preamp, bands: [...bands]));

  @override
  Future<void> stop() async {}
}

/// What each setting does is tested with the part that has it, in `player/`.
/// Here, the player shows its parts' settings and passes their changes on.
void main() {
  late _QuietEngine engine;
  late PlayerState player;
  late int notified;

  setUp(() {
    engine = _QuietEngine();
    player = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: engine,
    );
    notified = 0;
    player.addListener(() => notified++);
  });

  /// Expects [change] to be told to the player's listeners [times] times.
  void expectTold(int times, void Function() change) {
    notified = 0;
    change();
    expect(notified, times);
  }

  test("a change of the equalizer is told once, and reaches the engine", () {
    expectTold(1, () => player.setPreamp(20));
    expectTold(1, () => player.setEqBand(2, 10));
    expectTold(1, () => player.setEqEnabled(true));
    expectTold(1, () => player.setEqAuto(true));
    expect((player.preamp, player.eqBands[2]), (20, 10));
    expect((player.eqEnabled, player.eqAuto), (true, true));
    expect(engine.eqs, hasLength(4));

    expectTold(1, () => player.applyEq(5, List.filled(10, 6)));
    expect(engine.eqs.last.preamp, 5);
    expect(engine.eqs.last.bands, everyElement(6));
  });

  test("a change of a playback option is told once", () {
    expectTold(1, () => player.setVideoAutoResume(false));
    expectTold(1, () => player.setVideoAutoOpen(false));
    expectTold(1, () => player.setVideoAutoClose(false));
    expectTold(1, () => player.setVideoStopOnClose(false));
    expectTold(1, () => player.setAutoResume(false));
    expectTold(1, () => player.setCrossfade(true));
    expectTold(1, () => player.setKeepPitch(false));
    expectTold(1, () => player.setActualTime(true));
    expect(player.videoAutoResume, isFalse);
    expect(player.videoAutoOpen, isFalse);
    expect(player.videoAutoClose, isFalse);
    expect(player.videoStopOnClose, isFalse);
    expect(player.autoResume, isFalse);
    expect(player.crossfade, isTrue);
    expect(player.keepPitch, isFalse);
    expect(player.actualTime, isTrue);

    final mode = player.classicVis.mode;
    expectTold(1, player.cycleClassicVis);
    expect(player.classicVis.mode, isNot(mode));
    expectTold(
      1,
      () => player.setClassicVis(player.classicVis.copyWith(mode: mode)),
    );
    expect(player.classicVis.mode, mode);
  });

  test("a change of the window layout is told once", () {
    expectTold(1, () => player.setEqOpen(true));
    expectTold(1, () => player.setMainOpen(false));
    expectTold(1, () => player.setPlOpen(true));
    expectTold(1, () => player.setVideoOpen(true));
    expectTold(1, () => player.setLibraryOpen(true));
    expectTold(1, () => player.setAlbumArtOpen(true));
    expectTold(1, () => player.setTimeRemaining(true));
    expectTold(1, () => player.setAlwaysOnTop(true));
    expect(player.eqOpen, isTrue);
    expect(player.mainOpen, isFalse);
    expect(player.plOpen, isTrue);
    expect(player.videoOpen, isTrue);
    expect(player.libraryOpen, isTrue);
    expect(player.albumArtOpen, isTrue);
    expect(player.timeRemaining, isTrue);
    expect(player.alwaysOnTop, isTrue);

    expectTold(1, player.toggleTimeRemaining);
    expect(player.timeRemaining, isFalse);
    expectTold(1, player.toggleAlwaysOnTop);
    expect(player.alwaysOnTop, isFalse);
    expectTold(1, player.toggleVideoAlwaysOnTop);
    expect(player.videoAlwaysOnTop, isTrue);

    expectTold(1, player.toggleWindowShade);
    expectTold(1, player.toggleEqShade);
    expectTold(1, player.togglePlShade);
    expect(player.allShadesShaded, isTrue);
    expectTold(1, player.toggleAllShades);
    expect(
      (player.windowShade, player.eqShade, player.plShade),
      (false, false, false),
    );

    expectTold(1, player.toggleUiScale);
    expect(player.uiScale, 2);
    expectTold(1, () => player.setUiScale(1));
    expect(player.uiScale, 1);
    expectTold(0, () => player.setUiScale(1));
  });

  test("the player starts with the layout it is given", () {
    final started = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: _QuietEngine(),
      layout: const WindowLayoutState(
        videoAlwaysOnTop: true,
        eqOpen: true,
        mainOpen: false,
        uiScale: 3,
      ),
    );
    addTearDown(started.dispose);
    expect(started.videoAlwaysOnTop, isTrue);
    expect((started.eqOpen, started.mainOpen), (true, false));
    expect(started.uiScale, 2);
  });

  test("loading the equalizer and the options is told once each", () {
    expectTold(1, player.equalizer.load);
    expectTold(1, player.options.load);
    expect(engine.eqs, hasLength(1));
  });
}
