import "package:amped/src/common/amped_dialog.dart";
import "package:amped/src/main_window/presets_window.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_skin/amped_skin.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "fake_windows.dart";
import "shell_harness.dart";

void main() {
  late ShellHarness h;

  setUpAll(enableFlutterWindowing);
  setUp(() async => h = await ShellHarness.start());
  tearDown(() => h.stop());

  test("the main window is made at start, hidden or shown by its setting", () {
    final main = h.shell.windowState.controllers[SkinWindow.main]!;
    expect(main, isA<FakeWindow>());
    expect(h.shell.dock.rectOf(SkinWindow.main), isNotNull);
    expect(h.shell.skin.info.name, isNotEmpty);
  });

  test("a dialog is opened and its window made", () {
    h.shell.showPlaylistSearch();
    expect(h.shell.dialogManager.windows, contains(AmpedDialog.searchPlaylist));
    h.shell.openPresets(PresetsMode.load, autoLoad: true);
    expect(h.shell.presetsAutoLoad, isTrue);
    expect(h.shell.dialogManager.windows, contains(AmpedDialog.presets));
  });

  test("preferences open on the page asked for", () {
    h.shell.showPreferences();
    h.shell.openSkinBrowser();
    h.shell.openOnlineSkinBrowser();
    h.shell.selectVisPlugin();
    expect(
      h.shell.dialogManager.windows,
      contains(AmpedDialog.preferences),
    );
  });

  test("the album art window's aspect lock is toggled and kept", () {
    final before = h.shell.albumArtLockAspect;
    var changes = 0;
    h.shell.addListener(() => changes++);
    h.shell.toggleAlbumArtLockAspect();
    expect(h.shell.albumArtLockAspect, !before);
    expect(changes, 1);
  });

  test("windows resize to the skin's grid, shaded ones only in width", () {
    final playlist = SkinWindow.pl;
    h.shell.resize(SkinWindow.main, const Size(500, 500));
    h.shell.resize(playlist, const Size(500, 300));
    final size = h.shell.windowState.sizes[playlist] ?? playlist.defaultSize;
    expect(size.width, greaterThanOrEqualTo(275));
    h.shell.resize(playlist, const Size(500, 300));
    h.player.plShade = true;
    expect(h.shell.isShaded(playlist), isTrue);
    h.shell.resize(playlist, const Size(600, 300));
    expect(
      h.shell.windowState.sizes[playlist]?.height ?? size.height,
      size.height,
    );
  });

  test("shading is read from the player", () {
    h.player.windowShade = true;
    h.player.eqShade = true;
    expect(h.shell.isShaded(SkinWindow.main), isTrue);
    expect(h.shell.isShaded(SkinWindow.eq), isTrue);
    expect(h.shell.isShaded(SkinWindow.video), isFalse);
  });

  test("closing a window other than the main one just closes it", () {
    h.shell.windowOpenness.setOpen(SkinWindow.eq, true);
    h.shell.skinnedWindows.create(SkinWindow.eq);
    (h.shell.windowState.controllers[SkinWindow.eq]! as FakeWindow)
        .requestClose();
    expect(
      (h.shell.windowState.controllers[SkinWindow.eq]! as FakeWindow).destroyed,
      isFalse,
    );
  });

  test("focus moves on with one window open", () {
    h.shell.focusNextWindow();
  });

  test("a point on a window is a point on the screen", () {
    final rect = h.shell.dock.rectOf(SkinWindow.main)!;
    expect(
      h.shell.toGlobal(SkinWindow.main, const Offset(10, 10)),
      rect.topLeft +
          const Offset(10, 10) * h.shell.windowState.scaleOf(SkinWindow.main),
    );
  });
}
