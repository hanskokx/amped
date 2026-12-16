import "package:amped_file_info/amped_file_info.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_playback_preferences/amped_playback_preferences.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_system_tray/amped_system_tray.dart";
import "package:amped_updates/amped_updates.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:flutter/widgets.dart" show LocalizationsDelegate;

/// The delegates every [Localizations] widget in the app installs: the
/// shared [AppLocalizations] delegates plus one delegate per feature.
///
/// Transitional: once every feature sits behind a flow widget, that flow
/// widget registers its own feature delegate with a `Localizations.override`
/// and this list shrinks to [AppLocalizations.localizationsDelegates].
const List<LocalizationsDelegate<dynamic>> sharedLocalizationsDelegates = [
  ...AppLocalizations.localizationsDelegates,
  FileInfoLocalizations.delegate,
  LibraryBrowserLocalizations.delegate,
  NotificationsLocalizations.delegate,
  PlaybackPreferencesLocalizations.delegate,
  PlaylistLocalizations.delegate,
  RemoteSourcesLocalizations.delegate,
  SkinsLocalizations.delegate,
  SystemTrayLocalizations.delegate,
  UpdatesLocalizations.delegate,
  VideoCastLocalizations.delegate,
  VisualizationLocalizations.delegate,
];
