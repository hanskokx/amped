import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_playback_preferences/amped_playback_preferences.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_system_tray/amped_system_tray.dart";
import "package:amped_updates/amped_updates.dart";
import "package:amped_visualization/amped_visualization.dart";

import "../features/preferences/preferences_registry.dart";
import "../player/player_vis_source.dart";
import "amped_shell.dart";

/// Registers the pages of the Preferences dialog, in the order of its tree.
/// Each feature says what its page is; this says where it goes and gives it
/// what it shows.
PreferencesRegistry registerPreferencePages(AmpedShell shell) {
  final navigation = shell.preferences;
  return PreferencesRegistry()
    ..add(AudioPage.spec(settings: shell.player))
    ..add(VideoPage.spec(settings: shell.player))
    ..add(
      MediaLibraryPage.spec(
        changes: shell.libraryPreferencesChanged,
        settings: () => shell.libraryViewSettings,
        onChange: shell.changeLibraryViewSettings,
      ),
    )
    ..add(
      LibraryPreferencesPage.spec(
        sources: shell.sources,
        watchFolders: shell.watchFolders,
        onAddFolder: shell.libraryActions.addWatchFolder,
        startEditing: () => navigation.sourceToEdit,
        edits: () => navigation.sourceEdits,
      ),
      under: mediaLibraryPage,
    )
    ..add(
      DownloadsPage.spec(
        downloads: shell.downloads,
        artwork: shell.sources.artwork,
        listened: (location) => shell.sources.tagsOf(location)?.progress,
      ),
      under: mediaLibraryPage,
    )
    ..add(
      NotificationPreferencesPage.spec(
        notifications: shell.notifications,
        sources: shell.sources,
      ),
    )
    ..add(
      SystemTrayPage.spec(
        tray: shell.systemTray,
        onModeChanged: shell.setTrayMode,
        onMiniPlayerChanged: shell.setTrayMiniPlayer,
      ),
    )
    ..add(SkinsOverviewPage.spec(host: shell.skinsHost))
    ..add(
      SkinsBrowserPage.spec(
        host: shell.skinsHost,
        onAddSkin: shell.skinInstaller.addSkins,
      ),
      under: skinsPreferences,
    )
    ..add(
      SkinBrowserPage.spec(
        library: ArchiveSkinLibrary(),
        install: shell.skins.importArchive,
      ),
      under: skinsPreferences,
    )
    ..add(
      VisPage.spec(
        vis: shell.vis,
        source: PlayerVisSource(shell.player),
        onOpenStudio: shell.openVisStudio,
        onImport: shell.importVisPresets,
        onExport: shell.exportVisPreset,
        onRemove: shell.removeVisPreset,
      ),
    )
    ..add(UpdatePreferencesPage.spec(updates: shell.updates));
}
