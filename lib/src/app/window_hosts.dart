import "dart:ui" show Offset, Size;

import "package:amped_classic_skin/amped_classic_skin.dart"
    show PlaylistNavigator;
import "package:amped_library/amped_library.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/foundation.dart" show Listenable, ValueNotifier;
import "package:window_dock/window_dock.dart";

import "../player/online_art.dart";
import "dialog_manager.dart";
import "menu_host.dart";
import "modern_video.dart";
import "now_playing.dart";
import "shell_classic_host.dart";
import "vis_controller.dart";
import "window_state.dart";

/// What the tray asks of the app, on top of the menus it shows.
abstract interface class TrayShell implements DockMenus {
  DialogManager get dialogManager;

  void activateApplication();
}

/// What the menu bar asks of the app.
abstract interface class MenuBarShell implements AppSkinMenus, LibraryMenus {
  DockManager<SkinWindow> get dock;
  NowPlaying get nowPlaying;

  bool holdQuit();
  void showFromTray();
  void refreshSystemTrayMenu();
}

/// What the classic skin windows ask of the app, on top of the menus they
/// open.
abstract interface class ClassicShell implements MenuHost, Listenable {
  DockManager<SkinWindow> get dock;
  WindowState get windowState;
  ValueNotifier<String?> get songTitleOverride;
  PlaylistNavigator? get playlistNavigator;
  set playlistNavigator(PlaylistNavigator? value);

  void clickClassicVis();
  void closeMainWindow();
  void minimize();
  void resize(SkinWindow window, Size size);
  void showMenu(List<NativeMenuItem> items, Offset? position);
  Offset toGlobal(SkinWindow window, Offset skinPoint);
}

/// What the modern skin windows ask of the app, on top of the menus they
/// open.
abstract interface class ModernShell implements MenuHost, Listenable {
  ShellClassicHost get classic;
  DockManager<SkinWindow> get dock;
  WindowState get windowState;
  ModernVideo get modernVideo;
  OnlineArt get onlineArt;
  VisController get visualization;
  LibrarySourceManager get sources;
  ValueNotifier<String?> get songTitleOverride;

  bool get isMinimized;
  bool get mainIsCompanion;
  bool get videoFullscreen;
  bool isShaded(SkinWindow window);

  void activateApplication();
  void clickClassicVis();
  void closeMainWindow();
  void minimize();
  void resizeModern(String containerId, WasabiLayout layout, Size size);
  void showMainMenu();
  void showMenu(List<NativeMenuItem> items, Offset? position);
  Offset toGlobal(SkinWindow window, Offset skinPoint);
  void toggleShade(SkinWindow window);
  void zoomModernVideo(double zoom);
}
