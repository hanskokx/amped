import "package:material_ui/material_ui.dart";

import "../../../app/amped_shell.dart";
import "../../../skin/archive_skin_library.dart";
import "../preferences_page.dart";
import "pages/library_preferences_page.dart";
import "pages/media_library_page.dart";
import "pages/notification_preferences_page.dart";
import "pages/playback_page.dart";
import "pages/skin_browser_page.dart";
import "pages/skins_pages.dart";
import "pages/system_tray_page.dart";
import "pages/update_preferences_page.dart";
import "pages/video_page.dart";
import "pages/vis_page.dart";
import "preferences_layout.dart";
import "preferences_sidebar.dart";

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
                        shell: shell,
                      ),
                      PreferencesPage.skinsInstalled => SkinsBrowserPage(
                        shell: shell,
                        onAddSkin: shell.skinInstaller.addSkins,
                      ),
                      PreferencesPage.skinsOnline => SkinBrowserPage(
                        library: ArchiveSkinLibrary(),
                        install: shell.skins.importArchive,
                      ),
                      PreferencesPage.visualization => VisPage(
                        shell: shell,
                        active: page == candidate,
                      ),
                      PreferencesPage.video => VideoPage(
                        player: shell.player,
                      ),
                      PreferencesPage.playback => PlaybackPage(
                        player: shell.player,
                      ),
                      PreferencesPage.systemTray => SystemTrayPage(
                        shell: shell,
                      ),
                      PreferencesPage.mediaLibrary => MediaLibraryPage(
                        changes: shell.libraryPreferencesChanged,
                        settings: () => shell.libraryViewSettings,
                        onChange: shell.changeLibraryViewSettings,
                      ),
                      PreferencesPage.mediaSources => LibraryPreferencesPage(
                        shell: shell,
                      ),
                      PreferencesPage.notifications =>
                        NotificationPreferencesPage(shell: shell),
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
