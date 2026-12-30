import "dart:async";

import "package:amped_core/amped_core.dart";
import "package:amped_general_preferences/amped_general_preferences.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_playback_preferences/amped_playback_preferences.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_theme/amped_theme.dart";
import "package:amped_updates/amped_updates.dart";
import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";

import "../features/preferences/preferences_registry.dart";
import "mobile_home_widget.dart";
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
    this.under = const [],
  });

  /// The page as the registry and the chip bar know it.
  final PreferencesPageSpec spec;

  /// The page's groups, in [localizations], for the narrow list to render.
  final List<PreferenceGroup> Function(AppLocalizations localizations) groups;

  /// A line under the page's header, if it has one.
  final String Function(AppLocalizations localizations)? hint;

  /// A few words on what the page holds, for the section menu.
  final String Function(AppLocalizations localizations)? summary;

  /// The pages under this one in the wide screen's sidebar. The narrow list
  /// has no section for them: what they hold is among [groups].
  final List<PreferencesPageSpec> under;
}

/// The update settings, on a copy of the app that updates itself.
List<PreferenceGroup> _updateGroups(
  MobileShell shell,
  AppLocalizations localizations,
) => switch (shell.updates) {
  final updates? => updatePreferences(
    updates: updates,
    localizations: localizations,
  ),
  null => const [],
};

/// Only Android has home widgets so far.
List<PreferenceGroup> _homeWidgetGroups(AppLocalizations localizations) =>
    defaultTargetPlatform == TargetPlatform.android
    ? homeWidgetPreferences(
        Injector.instance<HomeWidgetStyleSetting>(),
        localizations,
      )
    : const [];

/// The pages of the phone's Preferences, in the order of its tree: General,
/// the Media Library (its sources first), Audio, Downloads and Backup. No
/// Video, Notifications or System Tray — a phone has none of those.
List<MobilePreferencePage> mobilePreferencePages(MobileShell shell) {
  // The library settings the pages show and change: the saved ones, or the
  // phone's own start when none were saved — what the library view starts
  // from, too.
  LibraryViewSettings librarySettings() =>
      shell.libraryViewSettings ?? phoneLibrarySettings;
  final appearance = Injector.instance<AppearanceService>();
  return [
    MobilePreferencePage(
      spec: generalPageSpec(
        appearance: appearance,
        more: (localizations) => [
          ..._homeWidgetGroups(localizations),
          ..._updateGroups(shell, localizations),
        ],
        moreChanges: shell.updates?.stream,
        moreListenable: Injector.instance<HomeWidgetStyleSetting>(),
      ),
      hint: (localizations) => lookupGeneralPreferencesLocalizations(
        Locale(localizations.localeName.split("_").first),
      ).generalPreferencesHint,
      summary: (localizations) => lookupGeneralPreferencesLocalizations(
        Locale(localizations.localeName.split("_").first),
      ).appearanceGroup,
      groups: (localizations) => [
        ...generalPreferences(
          appearance: appearance,
          localizations: localizations,
        ),
        ..._homeWidgetGroups(localizations),
        ..._updateGroups(shell, localizations),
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
      groups: (localizations) => [
        ..._sourcesGroups(shell, localizations),
        ...mediaLibraryPreferences(
          settings: librarySettings,
          onChange: shell.changeLibraryViewSettings,
          localizations: localizations,
          platform: PreferencePlatform.mobile,
        ),
      ],
      under: [_sourcesPageSpec(shell)],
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
      spec: backupPageSpec(
        settings: shell.backupSettings,
        onBackUp: () => unawaited(shell.backup.backUp()),
        onRestore: () => unawaited(shell.backup.restore()),
      ),
      hint: backupPageHint,
      summary: backupPageSummary,
      groups: (localizations) => backupPreferences(
        settings: shell.backupSettings,
        onBackUp: () => unawaited(shell.backup.backUp()),
        onRestore: () => unawaited(shell.backup.restore()),
        localizations: localizations,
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
    for (final spec in page.under) {
      registry.add(spec, under: page.spec.page);
    }
  }
  return registry;
}

/// The wide screen's Media Sources page: where there is room, the sources are
/// on the page itself.
PreferencesPageSpec _sourcesPageSpec(MobileShell shell) => PreferencesPageSpec(
  page: mediaSourcesPreferences,
  title: (localizations) => localizations.libraryMediaSources,
  icon: Icons.dns_outlined,
  // A request from a fold starts the page over, on the sheet.
  builder: (context, {required active}) => MobileSourcesView(
    key: ValueKey(shell.addSourceRequests),
    shell: shell,
    handheld: false,
    openPicker: shell.addSourceRequests != shell.addSourceShown,
  ),
);

/// The link to the sources page in the narrow list, where the sources are
/// managed.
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
