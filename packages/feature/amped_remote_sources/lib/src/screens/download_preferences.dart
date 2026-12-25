import "package:amped_downloads/amped_downloads.dart";
import "package:amped_library/amped_library.dart" show SourceSettings;
import "package:amped_preferences/amped_preferences.dart";
import "package:material_ui/material_ui.dart";

import "../generated/remote_sources_localizations.dart";
import "downloads_page.dart" show formatBytes;

/// The download settings as preference groups. [wifiOnly] offers holding
/// downloads on a metered connection, which only a phone can tell.
List<PreferenceGroup> downloadPreferences({
  required DownloadSettings settings,
  required RemoteSourcesLocalizations localizations,
  required bool wifiOnly,
}) {
  final l10n = localizations;
  String keep(int count) => count == SourceSettings.keepAllEpisodes
      ? l10n.sourceKeepAllEpisodes
      : l10n.sourceKeepEpisodesCount(count);
  return [
    PreferenceGroup(
      id: "allDownloads",
      title: l10n.downloadsAll,
      icon: Icons.save_alt,
      items: [
        if (wifiOnly)
          PreferenceToggle(
            id: "wifiOnly",
            label: l10n.downloadsWifiOnly,
            subtitle: l10n.downloadsWifiOnlyHint,
            icon: Icons.wifi,
            value: settings.wifiOnly,
            onChanged: (on) => settings.change(wifiOnly: on),
          ),
        PreferenceSelect<int>(
          id: "downloadLimit",
          label: l10n.downloadsLimit,
          subtitle: l10n.downloadsLimitHint,
          value: settings.limitBytes,
          values: DownloadSettings.limitChoices,
          labelOf: (bytes) =>
              bytes == 0 ? l10n.downloadsNoLimit : formatBytes(bytes),
          onChanged: (bytes) => settings.change(limitBytes: bytes),
        ),
      ],
    ),
    PreferenceGroup(
      id: "newPodcasts",
      title: l10n.downloadsNewPodcasts,
      hint: l10n.downloadsNewPodcastsHint,
      icon: Icons.podcasts,
      items: [
        PreferenceToggle(
          id: "autoDownload",
          label: l10n.sourceAutoDownload,
          value: settings.autoDownload,
          onChanged: (on) => settings.change(autoDownload: on),
        ),
        if (settings.autoDownload)
          PreferenceSelect<int>(
            id: "keepEpisodes",
            label: l10n.sourceKeepEpisodes,
            value: settings.keepEpisodes,
            values: SourceSettings.keepChoices,
            labelOf: keep,
            onChanged: (count) => settings.change(keepEpisodes: count),
          ),
        PreferenceToggle(
          id: "deletePlayed",
          label: l10n.sourceDeleteListened,
          value: settings.deletePlayed,
          onChanged: (on) => settings.change(deletePlayed: on),
        ),
      ],
    ),
  ];
}
