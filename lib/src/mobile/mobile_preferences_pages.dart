import "package:amped_core/amped_core.dart" show AppDestination;
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_playback_preferences/amped_playback_preferences.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:material_ui/material_ui.dart";

import "../features/preferences/preferences_registry.dart";
import "mobile_library_view.dart" show phoneLibrarySettings;
import "mobile_shell.dart";
import "mobile_sources_page.dart";

/// A page of the phone's Preferences: its spec — which the wide screen's
/// sidebar and the narrow screen's chip bar show it by — and the groups the
/// narrow screen's flat list renders under it.
class MobilePreferencePage {
  const MobilePreferencePage({
    required this.spec,
    required this.groups,
    this.hint,
    this.summary,
  });

  /// The page as the registry and the chip bar know it.
  final PreferencesPageSpec spec;

  /// The page's groups, in [localizations], for the narrow list to render.
  final List<PreferenceGroup> Function(AppLocalizations localizations) groups;

  /// A line under the page's header, if it has one.
  final String Function(AppLocalizations localizations)? hint;

  /// A few words on what the page holds, for the section menu.
  final String Function(AppLocalizations localizations)? summary;
}

/// The pages of the phone's Preferences, in the order of its tree: the Audio
/// and the Media Library's groups, and a link to the sources page. No Video,
/// Notifications, System Tray or Updates — a phone has none of those.
List<MobilePreferencePage> mobilePreferencePages(MobileShell shell) {
  // The library settings the pages show and change: the saved ones, or the
  // phone's own start when none were saved — what the library view starts
  // from, too.
  LibraryViewSettings librarySettings() =>
      shell.libraryViewSettings ?? phoneLibrarySettings;
  return [
    MobilePreferencePage(
      spec: AudioPage.spec(settings: shell.player),
      hint: (localizations) => localizations.audioPreferencesHint,
      summary: (localizations) => localizations.mobilePreferencesAudioSummary,
      groups: (localizations) => audioPreferences(
        settings: shell.player,
        localizations: localizations,
      ),
    ),
    MobilePreferencePage(
      spec: PreferencesPageSpec(
        page: mediaSourcesPreferences,
        title: (localizations) => localizations.libraryMediaSources,
        icon: Icons.dns_outlined,
        // Where there is room, the sources are on the page itself; the flat
        // list below links to them instead.
        // A request from a fold starts the page over, on the sheet.
        builder: (context, {required active}) => MobileSourcesView(
          key: ValueKey(shell.addSourceRequests),
          shell: shell,
          handheld: false,
          openPicker: shell.addSourceRequests != shell.addSourceShown,
        ),
      ),
      hint: (localizations) => localizations.mobileRemoteSourcesHint,
      summary: (localizations) => localizations.mobilePreferencesSourcesSummary,
      groups: (localizations) => _sourcesGroups(shell, localizations),
    ),
    if (shell.downloads case final downloads?)
      MobilePreferencePage(
        spec: DownloadsPage.spec(
          downloads: downloads,
          artwork: shell.sources.artwork,
          listened: (location) => shell.sources.tagsOf(location)?.progress,
        ),
        hint: (localizations) => localizations.downloadsHint,
        summary: (localizations) => localizations.downloadsHint,
        groups: (localizations) => [
          PreferenceGroup(
            id: "downloads",
            title: localizations.downloadsGroupTitle,
            icon: Icons.save_alt,
            items: [
              PreferenceAction(
                id: "manage",
                label: localizations.downloadsManage,
                subtitle: localizations.downloadsManageSummary(
                  downloads.records.length,
                  formatBytes(downloads.totalBytes),
                ),
                icon: Icons.download_for_offline_outlined,
                onPressed: shell.showDownloads,
              ),
            ],
          ),
        ],
      ),
    MobilePreferencePage(
      spec: MediaLibraryPage.spec(
        changes: shell.libraryPreferencesChanged,
        settings: librarySettings,
        onChange: shell.changeLibraryViewSettings,
        platform: PreferencePlatform.mobile,
      ),
      hint: (localizations) => localizations.mediaLibraryPrefsHint,
      summary: (localizations) => localizations.mobilePreferencesLibrarySummary,
      groups: (localizations) => mediaLibraryPreferences(
        settings: librarySettings,
        onChange: shell.changeLibraryViewSettings,
        localizations: localizations,
        platform: PreferencePlatform.mobile,
      ),
    ),
  ];
}

/// The registry of the phone's Preferences, for the wide screen's sidebar
/// layout: the pages [mobilePreferencePages] composes, each as its spec.
PreferencesRegistry registerMobilePreferencePages(MobileShell shell) {
  final registry = PreferencesRegistry();
  for (final page in mobilePreferencePages(shell)) {
    registry.add(page.spec);
  }
  return registry;
}

/// The Media Sources page's groups on a phone: the link to the sources
/// page, where the sources are managed.
List<PreferenceGroup> _sourcesGroups(
  MobileShell shell,
  AppLocalizations localizations,
) => [
  PreferenceGroup(
    id: "sources",
    title: localizations.librarySourcesSection,
    icon: Icons.dns_outlined,
    items: [
      PreferenceAction(
        id: "manage",
        label: localizations.mobileManageSources,
        subtitle: localizations.mobileManageSourcesHint,
        icon: Icons.dns_outlined,
        onPressed: () => shell.navigator.open(AppDestination.mediaSources),
      ),
    ],
  ),
];
