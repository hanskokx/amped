import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_general_preferences/amped_general_preferences.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_playback_preferences/amped_playback_preferences.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_system_tray/amped_system_tray.dart";
import "package:amped_theme/amped_theme.dart";
import "package:amped_updates/amped_updates.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:material_ui/material_ui.dart";

import "../features/preferences/preferences_registry.dart";
import "../platform/file_types.dart";
import "../platform/skin_icons.dart";
import "../player/player_vis_source.dart";
import "amped_shell.dart";
import "feature_flags.dart";

/// The update settings on the General page; a store's copy is updated by the
/// store, so it has none.
List<PreferenceGroup> generalUpdateGroups(
  AmpedShell shell,
  AppLocalizations localizations,
) => shell.storeCopy
    ? const []
    : updatePreferences(updates: shell.updates, localizations: localizations);

/// The switch for picture icons of skins, where this copy can draw them.
List<PreferenceGroup> skinFileGroups(
  SkinIcons? icons,
  AppLocalizations localizations,
) => icons == null
    ? const []
    : [
        PreferenceGroup(
          id: "skinFiles",
          title: localizations.skinFilesGroup,
          icon: Icons.image_outlined,
          items: [
            PreferenceToggle(
              id: "skinIcons",
              label: localizations.skinIconsLabel,
              subtitle: localizations.skinIconsHint,
              value: icons.enabled,
              onChanged: icons.setEnabled,
            ),
          ],
        ),
      ];

/// Registers the pages of the Preferences dialog, in the order of its tree.
/// Each feature says what its page is; this says where it goes and gives it
/// what it shows.
PreferencesRegistry registerPreferencePages(AmpedShell shell) {
  final navigation = shell.preferences;
  final openSkinStudio = AmpedFeature.skinStudio.isAvailable
      ? shell.openSkinStudio
      : null;
  final skinIcons = canShowSkinIcons
      ? SkinIcons(injector<KeyValueStore>())
      : null;
  final registry = PreferencesRegistry()
    ..add(
      generalPageSpec(
        appearance: injector<AppearanceService>(),
        more: (localizations) => [
          ...skinFileGroups(skinIcons, localizations),
          ...generalUpdateGroups(shell, localizations),
        ],
        moreListenable: skinIcons,
        moreChanges: shell.storeCopy ? null : shell.updates.stream,
      ),
    )
    ..add(audioPageSpec(settings: shell.player))
    ..add(videoPageSpec(settings: shell.player))
    ..add(
      mediaLibraryPageSpec(
        changes: shell.libraryPreferencesChanged,
        settings: () => shell.libraryViewSettings,
        onChange: shell.changeLibraryViewSettings,
      ),
    )
    ..add(
      libraryPreferencesPageSpec(
        sources: shell.sources,
        watchFolders: shell.watchFolders,
        onAddFolder: shell.libraryActions.addWatchFolder,
        startEditing: () => navigation.sourceToEdit,
        edits: () => navigation.sourceEdits,
        startAdding: navigation.takeSourceKindToAdd,
      ),
      under: mediaLibraryPage,
    )
    ..add(
      DownloadsPage.spec(
        downloads: shell.downloads,
        settings: shell.sources.downloadSettings,
        artwork: shell.sources.artwork,
        listened: (location) => shell.sources.tagsOf(location)?.progress,
      ),
      under: mediaLibraryPage,
    )
    ..add(
      notificationPreferencesPageSpec(
        notifications: shell.notifications,
        sources: shell.sources,
      ),
    )
    ..add(
      systemTrayPageSpec(
        tray: shell.systemTray,
        onModeChanged: shell.setTrayMode,
        onMiniPlayerChanged: shell.setTrayMiniPlayer,
      ),
    )
    ..add(
      skinsOverviewPageSpec(
        host: shell.skinsHost,
        onOpenStudio: openSkinStudio,
      ),
    )
    ..add(
      skinsBrowserPageSpec(
        host: shell.skinsHost,
        onAddSkin: shell.skinInstaller.addSkins,
        onOpenStudio: openSkinStudio,
      ),
      under: skinsPreferences,
    )
    ..add(
      SkinBrowserPage.spec(
        library: ArchiveSkinLibrary(),
        install: shell.skins.importArchive,
        onReportBug: shell.skinsHost.reportBug,
      ),
      under: skinsPreferences,
    )
    ..add(
      visPageSpec(
        vis: shell.vis,
        source: PlayerVisSource(shell.player),
        onOpenStudio: shell.openVisStudio,
        onImport: shell.importVisPresets,
        onExport: shell.exportVisPreset,
        onRemove: shell.removeVisPreset,
      ),
    );
  // Only where discs can be read is there anything to rip.
  if (shell.audioCd != null) {
    registry.add(
      ripPageSpec(
        settings: shell.ripSettings,
        chooseFolder: shell.chooseRipFolder,
      ),
    );
  }
  return registry;
}
