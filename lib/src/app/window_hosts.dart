import "dart:ui" show Offset, Size;

import "package:amped_classic_skin/amped_classic_skin.dart"
    show PlaylistNavigator;
import "package:amped_library/amped_library.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_system_tray/amped_system_tray.dart" show TrayController;
import "package:flutter/foundation.dart" show Listenable, ValueNotifier;
import "package:window_dock/window_dock.dart";

import "../player/online_art.dart";
import "dialog_manager.dart";
import "menu_host.dart";
import "modern_video.dart";
import "now_playing.dart";
import "shell_classic_host.dart";
import "skinned_windows.dart";
import "vis_controller.dart";
import "window_platform.dart";
import "window_state.dart";

/// What the tray asks of the app, on top of the menus it shows.
abstract interface class TrayShell implements DockMenus {
  DialogManager get dialogManager;

  /// The player's own window: minimize, and bring forward.
  SkinnedWindows get skinnedWindows;
}

/// What the menu bar asks of the app.
abstract interface class MenuBarShell implements AppSkinMenus, LibraryMenus {
  /// Whether the app offers Buy Me a Coffee.
  bool get offersCoffee;

  DockManager<SkinWindow> get dock;
  NowPlaying get nowPlaying;

  /// The tray, which the menu bar tells to show and refresh.
  TrayController get tray;

  /// The item [id] of the skin studio's menus was picked.
  void pickStudioMenu(String id);
}

/// What the classic skin windows ask of the app, on top of the menus they
/// open.
abstract interface class ClassicShell implements MenuHost, Listenable {
  /// How the native windows and screens are reached.
  WindowPlatform get platform;

  DockManager<SkinWindow> get dock;
  WindowState get windowState;
  ValueNotifier<String?> get songTitleOverride;
  PlaylistNavigator? get playlistNavigator;
  set playlistNavigator(PlaylistNavigator? value);

  /// The player's own window: minimize, and bring forward.
  SkinnedWindows get skinnedWindows;

  void clickClassicVis();
  void closeMainWindow();
  void resize(SkinWindow window, Size size);
  void showMenu(List<NativeMenuItem> items, Offset? position);
  Offset toGlobal(SkinWindow window, Offset skinPoint);
}

/// What the modern skin windows ask of the app, on top of the menus they
/// open.
abstract interface class ModernShell implements MenuHost, Listenable {
  /// How the native windows and screens are reached.
  WindowPlatform get platform;

  ShellClassicHost get classic;
  DockManager<SkinWindow> get dock;
  WindowState get windowState;
  ModernVideo get modernVideo;
  OnlineArt get onlineArt;
  VisController get visualization;
  LibrarySourceManager get sources;
  ValueNotifier<String?> get songTitleOverride;

  /// The player's own windows.
  SkinnedWindows get skinnedWindows;

  bool get videoFullscreen;
  bool isShaded(SkinWindow window);

  void clickClassicVis();
  void closeMainWindow();
  void showMainMenu();
  void showMenu(List<NativeMenuItem> items, Offset? position);
  Offset toGlobal(SkinWindow window, Offset skinPoint);
}
