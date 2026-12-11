import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart" show AppDestination;
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:flutter/widgets.dart";
import "package:window_dock/window_dock.dart";

import "../player/player_state.dart";
import "amped_menus.dart";
import "window_hosts.dart";

/// What the classic skin windows need from the app, over [WindowsHost].
class ShellClassicHost implements ClassicHost {
  ShellClassicHost(this.shell);

  final ClassicShell shell;

  late final Listenable _changes = Listenable.merge([shell, shell.dock]);

  @override
  void addListener(VoidCallback listener) => _changes.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _changes.removeListener(listener);

  @override
  ClassicSkinData? get skin => shell.skins.current.classicData;

  @override
  PlayerState get player => shell.player;

  @override
  ValueNotifier<String?> get songTitleOverride => shell.songTitleOverride;

  @override
  PlaylistNavigator? get playlistNavigator => shell.playlistNavigator;

  @override
  set playlistNavigator(PlaylistNavigator? navigator) =>
      shell.playlistNavigator = navigator;

  @override
  Size baseSize(SkinWindow window) => shell.windowState.baseSize(window);

  @override
  Size fullSize(SkinWindow window) => shell.windowState.fullSize(window);

  @override
  void resize(SkinWindow window, Size size) => shell.resize(window, size);

  @override
  void setOpen(SkinWindow window, bool open) =>
      shell.windowOpenness.setOpen(window, open);

  @override
  void toggle(SkinWindow window) => shell.windowOpenness.toggle(window);

  @override
  bool isWindowVisible(SkinWindow window) => shell.dock.isVisible(window);

  @override
  Offset windowOrigin(SkinWindow window) =>
      shell.dock.rectOf(window)?.topLeft ?? Offset.zero;

  @override
  Offset get cursorPosition => NativeScreen.cursorPosition();

  @override
  Offset toGlobal(SkinWindow window, Offset skinPoint) =>
      shell.toGlobal(window, skinPoint);

  @override
  void showMenu(ClassicMenu menu, Offset? position) {
    final playlist = shell.player.playlist;
    shell.showMenu(switch (menu) {
      ClassicMenu.main => AmpedMenus.main(shell),
      ClassicMenu.options => AmpedMenus.options(shell),
      ClassicMenu.visualization => AmpedMenus.visualization(shell),
      ClassicMenu.eqPresets => AmpedMenus.eqPresets(shell),
      ClassicMenu.playlistContext => AmpedMenus.playlistContext(shell),
      ClassicMenu.playlistAdd => AmpedMenus.playlistAdd(shell),
      ClassicMenu.playlistRemove => PlaylistMenu.remove(
        playlist,
        shell.localizations,
      ),
      ClassicMenu.playlistRemoveMisc => PlaylistMenu.removeMisc(
        playlist,
        shell.localizations,
      ),
      ClassicMenu.playlistSelect => PlaylistMenu.select(
        playlist,
        shell.localizations,
      ),
      ClassicMenu.playlistMisc => PlaylistMenu.misc(
        playlist,
        shell.localizations,
        onFileInfo: shell.requests.showSelectedFileInfo,
      ),
      ClassicMenu.playlistFileInfo => PlaylistMenu.fileInfo(
        shell.localizations,
        onFileInfo: shell.requests.showSelectedFileInfo,
      ),
      ClassicMenu.playlistSort => PlaylistMenu.sort(
        playlist,
        shell.localizations,
      ),
      ClassicMenu.playlistMiscOptions => PlaylistMenu.miscOptions(
        playlist,
        shell.localizations,
      ),
      ClassicMenu.playlistList => AmpedMenus.playlistList(shell),
    }, position);
  }

  @override
  Future<void> openFiles() => shell.files.openFiles();

  @override
  Future<void> openFolder() => shell.files.openFolder();

  @override
  Future<void> openUrl() => shell.files.openUrl();

  @override
  Future<void> addFiles() => shell.files.addFiles();

  @override
  Future<void> addFolder() => shell.files.addFolder();

  @override
  Future<void> addUrl() => shell.files.addUrl();

  @override
  Future<void> loadList() => shell.files.loadList();

  @override
  Future<void> saveList() => shell.files.saveList();

  @override
  void minimize() => shell.skinnedWindows.minimize();

  @override
  Future<void> quit() => shell.quitSequence.quit();

  @override
  void closeMainWindow() => shell.closeMainWindow();

  @override
  void clickClassicVis() => shell.clickClassicVis();

  @override
  void showAbout() => shell.navigator.open(AppDestination.about);

  @override
  void showFileInfo() => shell.requests.showCurrentFileInfo();
}
