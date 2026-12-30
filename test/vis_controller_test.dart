import "package:amped/src/app/dialog_manager.dart";
import "package:amped/src/app/vis_controller.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "vis_test_host.dart";

/// No dialog is ever open: the visualization stays out of fullscreen.
class _NoDialogs implements DialogManager {
  @override
  Map<AmpedDialog, Never> get windows => const {};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestVisHost vis;

  // The skin's own "the visualization has a window of its own" option.
  late bool detached;

  // Whether the skin shows its video slot with no video to play, and how
  // often it was asked for the visualization there instead.
  late bool idleVideo;
  late int taken;

  setUp(() {
    detached = false;
    idleVideo = false;
    taken = 0;
    vis = TestVisHost(
      PlayerAssembly.create(
        store: MemoryKeyValueStore(),
        engine: AudioEngine(),
      ),
    );
  });

  VisController controller({required bool slotsOnly}) => VisController(
    vis: vis,
    dialogs: _NoDialogs(),
    dock: DockManager<SkinWindow>(
      primary: SkinWindow.main,
      workAreas: () => const <Rect>[],
    ),
    scripts: () => null,
    slotsOnly: () => slotsOnly,
    playerChanged: () {},
    detached: () => detached,
    reattach: () => detached = false,
    idleVideoSlot: () => idleVideo,
    showOverVideo: () => taken++,
  );

  Future<void> wait() => Future<void>.delayed(
    VisController.reattachDelay + const Duration(milliseconds: 100),
  );

  test("a skin with only slots gets no window, and closing the slot stops "
      "the plug-in", () {
    final visualization = controller(slotsOnly: true);
    visualization.setRunning(true);
    expect(visualization.isOpen, isTrue);
    expect(visualization.windowShows, isFalse);
    visualization.attachSlot();
    expect(visualization.isOpen, isTrue);
    visualization.detachSlot();
    expect(vis.isRunning, isFalse);
    expect(visualization.isOpen, isFalse);
  });

  test("closing the slot closes a plug-in that was running before it, "
      "instead of moving it to a window", () {
    final visualization = controller(slotsOnly: false);
    visualization.setRunning(true);
    visualization.attachSlot();
    expect(visualization.isOpen, isFalse);
    visualization.detachSlot();
    expect(vis.isRunning, isFalse);
    expect(visualization.isOpen, isFalse);
  });

  test("a plug-in the skin takes out of its slot gets its own window", () {
    final visualization = controller(slotsOnly: false);
    visualization.attachSlot();
    // Before the slot is gone, as when the player is windowshaded.
    visualization.showComponent();
    visualization.detachSlot();
    expect(vis.isRunning, isTrue);
    expect(visualization.windowShows, isTrue);
  });

  test("a skin can show the plug-in again once its slot is gone", () {
    final visualization = controller(slotsOnly: false);
    visualization.attachSlot();
    visualization.detachSlot();
    visualization.showComponent();
    expect(visualization.windowShows, isTrue);
  });

  test("a slot that takes the plug-in back closes it again", () {
    final visualization = controller(slotsOnly: false);
    visualization.attachSlot();
    visualization.showComponent();
    visualization.detachSlot();
    visualization.attachSlot();
    visualization.detachSlot();
    expect(vis.isRunning, isFalse);
  });

  test("a plug-in in a slot stays on for the next skin", () {
    final visualization = controller(slotsOnly: false);
    visualization.attachSlot();
    visualization.skinChanging();
    visualization.detachSlot();
    expect(vis.isRunning, isTrue);
  });

  test("a detached plug-in that shows nowhere is attached again", () async {
    final visualization = controller(slotsOnly: false);
    detached = true;
    visualization.followDetached();
    await wait();
    expect(detached, isFalse);
  });

  test("closing a detached plug-in's window attaches it again", () async {
    final visualization = controller(slotsOnly: false);
    detached = true;
    visualization.showComponent();
    visualization.followDetached();
    await wait();
    expect(detached, isTrue);
    vis.stop();
    visualization.changed();
    await wait();
    expect(detached, isFalse);
  });

  test(
    "it stays detached while it moves from its slot to its window",
    () async {
      final visualization = controller(slotsOnly: false);
      visualization.attachSlot();
      // As the skin detaches it: its slot closes, then its window is asked
      // for.
      detached = true;
      visualization.detachSlot();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      visualization.showComponent();
      await wait();
      expect(detached, isTrue);
      expect(visualization.windowShows, isTrue);
      vis.stop();
    },
  );

  test("reattaching takes over a slot showing no video", () async {
    final visualization = controller(slotsOnly: false);
    detached = true;
    idleVideo = true;
    visualization.followDetached();
    await wait();
    expect(taken, 1);
  });

  test("reattached with the slot closed, it takes over the next time the "
      "slot opens with no video, once", () async {
    final visualization = controller(slotsOnly: false);
    detached = true;
    visualization.followDetached();
    await wait();
    expect(taken, 0);
    // A video playing keeps its slot.
    visualization.takeVideoSlot();
    expect(taken, 0);
    idleVideo = true;
    visualization.takeVideoSlot();
    visualization.takeVideoSlot();
    expect(taken, 1);
  });

  test("a video slot is left alone when nothing was reattached", () {
    final visualization = controller(slotsOnly: false);
    idleVideo = true;
    visualization.takeVideoSlot();
    expect(taken, 0);
  });

  test(
    "once it has been in a slot again, the video slot is left alone",
    () async {
      final visualization = controller(slotsOnly: false);
      detached = true;
      visualization.followDetached();
      await wait();
      visualization.attachSlot();
      visualization.detachSlot();
      idleVideo = true;
      visualization.takeVideoSlot();
      expect(taken, 0);
    },
  );
}
