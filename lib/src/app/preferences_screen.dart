import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_system_tray/amped_system_tray.dart";
import "package:amped_updates/amped_updates.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:material_ui/material_ui.dart";

import "../features/preferences/preferences_page.dart";
import "../features/preferences/screens/pages/playback_page.dart";
import "../features/preferences/screens/pages/video_page.dart";
import "../features/preferences/screens/preferences_layout.dart";
import "../features/preferences/screens/preferences_sidebar.dart";
import "../player/player_vis_source.dart";
import "amped_shell.dart";

/// The Preferences dialog with the original's page tree.
class PreferencesScreen extends StatelessWidget {
  const PreferencesScreen({required this.shell, super.key});

  final AmpedShell shell;

  @override
  Widget build(BuildContext context) {
    final navigation = shell.preferences;
    return ListenableBuilder(
      listenable: navigation,
      builder: (context, _) {
        final page = navigation.page;
        return PreferencesLayout(
          sidebar: PreferencesSidebar(navigation: navigation),
          // Pages are mounted on their first visit, then kept alive by
          // the IndexedStack, so switching back doesn't rebuild them.
          page: IndexedStack(
            index: PreferencesPage.values.indexOf(page),
            children: [
              for (final candidate in PreferencesPage.values)
                if (navigation.hasVisited(candidate))
                  KeyedSubtree(
                    key: ValueKey(candidate),
                    child: switch (candidate) {
                      PreferencesPage.skins => SkinsOverviewPage(
                        host: shell.skinsHost,
                      ),
                      PreferencesPage.skinsInstalled => SkinsBrowserPage(
                        host: shell.skinsHost,
                        onAddSkin: shell.skinInstaller.addSkins,
                      ),
                      PreferencesPage.skinsOnline => SkinBrowserPage(
                        library: ArchiveSkinLibrary(),
                        install: shell.skins.importArchive,
                      ),
                      PreferencesPage.visualization => VisPage(
                        vis: shell.vis,
                        source: PlayerVisSource(shell.player),
                        onOpenStudio: shell.openVisStudio,
                        onImport: shell.importVisPresets,
                        onExport: shell.exportVisPreset,
                        onRemove: shell.removeVisPreset,
                        active: page == candidate,
                      ),
                      PreferencesPage.video => VideoPage(
                        player: shell.player,
                      ),
                      PreferencesPage.playback => PlaybackPage(
                        player: shell.player,
                      ),
                      PreferencesPage.systemTray => SystemTrayPage(
                        tray: shell.systemTray,
                        onModeChanged: shell.setTrayMode,
                        onMiniPlayerChanged: shell.setTrayMiniPlayer,
                      ),
                      PreferencesPage.mediaLibrary => MediaLibraryPage(
                        changes: shell.libraryPreferencesChanged,
                        settings: () => shell.libraryViewSettings,
                        onChange: shell.changeLibraryViewSettings,
                      ),
                      PreferencesPage.mediaSources => LibraryPreferencesPage(
                        // Each request to edit a source starts the page over,
                        // on that source's form.
                        key: ValueKey(navigation.sourceEdits),
                        startEditing: navigation.sourceToEdit,
                        sources: shell.sources,
                        watchFolders: shell.watchFolders,
                        onAddFolder: shell.libraryActions.addWatchFolder,
                      ),
                      PreferencesPage.notifications =>
                        NotificationPreferencesPage(
                          notifications: shell.notifications,
                          sources: shell.sources,
                        ),
                      PreferencesPage.updates => UpdatePreferencesPage(
                        updates: shell.updates,
                      ),
                    },
                  )
                else
                  const SizedBox.shrink(),
            ],
          ),
        );
      },
    );
  }
}
