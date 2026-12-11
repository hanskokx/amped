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

/// What the app's menus ask of the app: the services they read and the few
/// window and dialog actions they start. The shell answers it today; the
/// services it is made of replace it as the shell is taken apart.
abstract interface class MenuHost {
  // What the menus read.
  AppLocalizations get localizations;
  PlayerState get player;
  Skin get skin;
  SkinManager get skins;
  WasabiHost get wasabiHost;
  WasabiScriptRuntime? get wasabiScripts;
  VisHost get vis;
  NotificationsBloc get notifications;
  MediaLibrary get library;
  Ratings get ratings;
  SavedPlaylists get savedPlaylists;
  VideoCastController get chromecast;
  NowPlayingArt get albumArt;
  CoverArt get covers;
  bool get albumArtLockAspect;

  // The tray.
  TrayPopup get trayPopup;
  TrayArtwork get trayArtwork;
  TrayMiniPlayerPrefs get trayMiniPlayer;
  bool get trayActive;
  bool get hiddenToTray;

  /// The accent color (ARGB) of the active skin's theme.
  int get skinAccent;

  // What they start.
  FileActions get files;
  LibraryActions get libraryActions;
  DialogRequests get requests;
  DialogManager get dialogManager;

  bool isOpen(SkinWindow window);
  void setOpen(SkinWindow window, bool open);
  void toggle(SkinWindow window);
  bool switchModernLayout(SkinWindow window, String? name);
  void openPresets(PresetsMode mode, {bool autoLoad = false});
  void showPreferences([PreferencesPage? page]);
  void openSkinBrowser();
  void openOnlineSkinBrowser();
  void toggleVisPlugin();
  void selectVisPlugin();
  void zoomVideo(double zoom);
  void toggleVideoFullscreen();
  void toggleAlbumArtLockAspect();
  void toggleTrayWindows();
  Future<void> castTo(CastTarget target);
  Future<void> quit();
}
