import "package:amped_core/amped_core.dart" show AppNavigator;
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_playlist/amped_playlist.dart" show PlaylistEntry;
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_system_tray/amped_system_tray.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

import "../main_window/presets_window.dart";
import "../player/album_art.dart";
import "../player/player_state.dart";
import "bookmark_actions.dart";
import "cast_playback.dart";
import "cover_art.dart";
import "dialog_manager.dart";
import "dialog_requests.dart";
import "file_actions.dart";
import "library_actions.dart";
import "modern_layouts.dart";
import "quit_sequence.dart";
import "tray_popup.dart";
import "video_window.dart";
import "window_openness.dart";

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

  /// How the app ends.
  QuitSequence get quitSequence;

  /// Which windows are open, and the way to open and close them.
  WindowOpenness get windowOpenness;
  void openPresets(PresetsMode mode, {bool autoLoad = false});
  void showPreferences([PreferencesPage? page]);
}

/// The media library, the files that are opened, and the lists.
abstract interface class LibraryMenus implements MenuBase {
  FileActions get files;

  /// Opens the Radio explorer.
  void showRadio();

  /// What a playlist's menu offers for the radio streams among [entries]:
  /// keeping them as favorites, or letting them go.
  List<NativeMenuItem> radioFavoriteItems(Iterable<PlaylistEntry> entries);

  /// The "Generate playlist" entry for some entries of the playlist.
  List<NativeMenuItem> generateItems(List<PlaylistEntry> entries);
  LibraryActions get libraryActions;
  BookmarkActions get bookmarkActions;

  /// Shows the bookmarks in the Media Library, to edit them.
  void editBookmarks();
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

  /// How the windows of a modern skin follow their layouts.
  ModernLayouts get modernLayouts;

  void openSkinBrowser();
  void openOnlineSkinBrowser();

  /// Says that the skin [name], picked from a menu, could not be loaded.
  void reportSkinLoadFailure(String name);

  /// Skins > Skin Studio... and Window > Studio: the studio's window.
  void openSkinStudio();

  /// Window > Studio: the visualizer studio's window.
  void openVisStudio();
}

abstract interface class VisMenus implements MenuBase {
  VisHost get vis;

  void toggleVisPlugin();
  void selectVisPlugin();
}

/// The system tray and what its menu and mini player show.
abstract interface class TrayMenus implements MenuBase {
  /// Whether the icon is there, whether the windows are hidden to it, and what
  /// its mini player shows.
  TrayController get tray;
  TrayPopup get trayPopup;
  TrayArtwork get trayArtwork;

  /// The accent color (ARGB) of the active skin's theme.
  int get skinAccent;
}

/// Video, casting and the album art.
abstract interface class MediaMenus implements MenuBase {
  VideoCastController get chromecast;

  /// Hands what is playing to a cast device.
  CastPlayback get casting;

  /// The video windows' size, fit and fullscreen.
  VideoWindow get videoWindow;
  NowPlayingArt get albumArt;
  CoverArt get covers;
  bool get albumArtLockAspect;
  DialogManager get dialogManager;

  void toggleAlbumArtLockAspect();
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
