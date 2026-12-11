import "package:amped_core/amped_core.dart" show AppNavigator;
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_system_tray/amped_system_tray.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:amped_wasabi/amped_wasabi.dart";

import "../features/preferences/preferences_page.dart";
import "../main_window/presets_window.dart";
import "../player/album_art.dart";
import "../player/player_state.dart";
import "cover_art.dart";
import "dialog_manager.dart";
import "dialog_requests.dart";
import "file_actions.dart";
import "library_actions.dart";
import "tray_popup.dart";

/// What every menu reads: its words and the player.
abstract interface class MenuBase {
  AppLocalizations get localizations;
  PlayerState get player;
}

/// The app's own windows and dialogs, and the ways to move between them.
abstract interface class AppMenus implements MenuBase {
  DialogRequests get requests;
  NotificationsBloc get notifications;

  /// How the app moves to its preferences and its about page.
  AppNavigator get navigator;

  bool isOpen(SkinWindow window);
  void setOpen(SkinWindow window, bool open);
  void toggle(SkinWindow window);
  void openPresets(PresetsMode mode, {bool autoLoad = false});
  void showPreferences([PreferencesPage? page]);
  Future<void> quit();
}

/// The media library, the files that are opened, and the lists.
abstract interface class LibraryMenus implements MenuBase {
  FileActions get files;
  LibraryActions get libraryActions;
  MediaLibrary get library;
  Ratings get ratings;
  SavedPlaylists get savedPlaylists;
}

/// The skin, its color themes and options, and the skin browsers.
abstract interface class SkinMenus implements MenuBase {
  Skin get skin;
  SkinManager get skins;
  WasabiHost get wasabiHost;
  WasabiScriptRuntime? get wasabiScripts;

  bool switchModernLayout(SkinWindow window, String? name);
  void openSkinBrowser();
  void openOnlineSkinBrowser();
}

abstract interface class VisMenus implements MenuBase {
  VisHost get vis;

  void toggleVisPlugin();
  void selectVisPlugin();
}

/// The system tray and what its menu and mini player show.
abstract interface class TrayMenus implements MenuBase {
  TrayPopup get trayPopup;
  TrayArtwork get trayArtwork;
  TrayMiniPlayerPrefs get trayMiniPlayer;
  bool get trayActive;
  bool get hiddenToTray;

  /// The accent color (ARGB) of the active skin's theme.
  int get skinAccent;

  void toggleTrayWindows();
}

/// Video, casting and the album art.
abstract interface class MediaMenus implements MenuBase {
  VideoCastController get chromecast;
  NowPlayingArt get albumArt;
  CoverArt get covers;
  bool get albumArtLockAspect;
  DialogManager get dialogManager;

  void zoomVideo(double zoom);
  void toggleVideoFullscreen();
  void toggleAlbumArtLockAspect();
  Future<void> castTo(CastTarget target);
}

/// What the menus that mix two kinds of thing ask of the app.
abstract interface class AppLibraryMenus implements AppMenus, LibraryMenus {}

abstract interface class AppSkinMenus implements AppMenus, SkinMenus {}

abstract interface class MediaSkinMenus implements MediaMenus, SkinMenus {}

abstract interface class DockMenus implements AppMenus, SkinMenus, TrayMenus {}

/// Everything the menus ask of the app: the services they read and the few
/// window and dialog actions they start. Each menu asks only for the kinds it
/// uses, so a test gives it only those; this is for the ones that build
/// the others.
abstract interface class MenuHost
    implements
        AppLibraryMenus,
        AppSkinMenus,
        MediaSkinMenus,
        DockMenus,
        VisMenus {}
