import "package:amped_core/amped_core.dart";
import "package:amped_general_preferences/amped_general_preferences.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_playback_preferences/amped_playback_preferences.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_theme/amped_theme.dart";
import "package:amped_updates/amped_updates.dart";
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
/// Notifications or System Tray — a phone has none of those. Updates only on
/// a copy no store looks after.
List<MobilePreferencePage> mobilePreferencePages(MobileShell shell) {
  // The library settings the pages show and change: the saved ones, or the
  // phone's own start when none were saved — what the library view starts
  // from, too.
  LibraryViewSettings librarySettings() =>
      shell.libraryViewSettings ?? phoneLibrarySettings;
  final appearance = injector<AppearanceService>();
  return [
    MobilePreferencePage(
      spec: generalPageSpec(appearance: appearance),
      hint: (localizations) => lookupGeneralPreferencesLocalizations(
        Locale(localizations.localeName.split("_").first),
      ).generalPreferencesHint,
      summary: (localizations) => lookupGeneralPreferencesLocalizations(
        Locale(localizations.localeName.split("_").first),
      ).appearanceGroup,
      groups: (localizations) => generalPreferences(
        appearance: appearance,
        localizations: localizations,
      ),
    ),
    MobilePreferencePage(
      spec: audioPageSpec(settings: shell.player),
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
          settings: shell.sources.downloadSettings,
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
          if (shell.sources.downloadSettings case final settings?)
            ...downloadPreferences(
              settings: settings,
              localizations: lookupRemoteSourcesLocalizations(
                Locale(localizations.localeName),
              ),
              wifiOnly: true,
            ),
        ],
      ),
    MobilePreferencePage(
      spec: mediaLibraryPageSpec(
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
    if (shell.updates case final updates?) _updatesPage(updates),
  ];
}

/// The Updates page, on a copy of the app that updates itself.
MobilePreferencePage _updatesPage(UpdatesBloc updates) {
  UpdatesLocalizations l10n(AppLocalizations localizations) =>
      lookupUpdatesLocalizations(
        Locale(localizations.localeName.split("_").first),
      );
  return MobilePreferencePage(
    spec: updatePreferencesPageSpec(updates: updates),
    hint: (localizations) => l10n(localizations).updatePreferencesHint,
    groups: (localizations) {
      final text = l10n(localizations);
      final installs = updates.state.target != null;
      final mode = updates.state.mode;
      return [
        PreferenceGroup(
          id: "updateChecks",
          title: text.updateChecksSection,
          icon: Icons.system_update_alt,
          items: [
            PreferenceChoice<UpdateMode>(
              id: "updateMode",
              label: text.updatePreferences,
              icon: Icons.system_update_alt,
              // Where the app can't install, automatic only notifies.
              value: !installs && mode == UpdateMode.automatic
                  ? UpdateMode.notify
                  : mode,
              values: [
                if (installs) UpdateMode.automatic,
                UpdateMode.notify,
                UpdateMode.off,
              ],
              labelOf: (mode) => switch (mode) {
                UpdateMode.automatic => text.updateModeAutomatic,
                UpdateMode.notify => text.updateModeNotify,
                UpdateMode.off => text.updateModeOff,
              },
              onChanged: (mode) => updates.add(UpdatesModeChanged(mode)),
            ),
          ],
        ),
      ];
    },
  );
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
