import "package:amped_l10n/amped_l10n.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:material_ui/material_ui.dart";

import "../contracts/playback_settings.dart";
import "../generated/playback_preferences_localizations.dart";

/// The Audio page of the Preferences dialog.
const PreferencesPage audioPage = PreferencesPage("audio");

/// The Audio page's groups: whether podcasts and audiobooks pick up where
/// they were left off without asking, how playback goes on between tracks,
/// whether changing the speed keeps the pitch, and what the time displays
/// count. The app composes them into the page; both platforms render them.
List<PreferenceGroup> audioPreferences({
  required PlaybackSettings settings,
  required AppLocalizations localizations,
}) {
  // The titles and hints that are not the app's belong to the playback
  // preferences feature; the app composes the groups and only holds the
  // app's localizations, so the feature's are looked up.
  final l10n = lookupPlaybackPreferencesLocalizations(
    Locale(localizations.localeName.split("_").first),
  );
  return [
    PreferenceGroup(
      id: "audiobooksAndPodcasts",
      title: l10n.audiobooksAndPodcasts,
      icon: Icons.headphones_outlined,
      items: [
        PreferenceToggle(
          id: "autoResume",
          label: localizations.autoResume,
          subtitle: l10n.autoResumeHint,
          icon: Icons.restore,
          value: settings.autoResume,
          onChanged: settings.setAutoResume,
        ),
      ],
    ),
    PreferenceGroup(
      id: "playback",
      title: l10n.playbackPreferences,
      icon: Icons.play_circle_outline,
      items: [
        PreferenceToggle(
          id: "crossfade",
          label: localizations.crossfade,
          subtitle: l10n.crossfadeHint,
          icon: Icons.blur_on,
          value: settings.crossfade,
          onChanged: settings.setCrossfade,
        ),
        PreferenceToggle(
          id: "keepPitch",
          label: localizations.keepPitch,
          subtitle: l10n.keepPitchHint,
          icon: Icons.graphic_eq,
          value: settings.keepPitch,
          onChanged: settings.setKeepPitch,
        ),
        PreferenceToggle(
          id: "timeRemaining",
          label: localizations.timeRemaining,
          subtitle: l10n.timeRemainingHint,
          icon: Icons.timer_outlined,
          value: settings.timeRemaining,
          onChanged: settings.setTimeRemaining,
        ),
        PreferenceToggle(
          id: "actualTime",
          label: localizations.actualTime,
          subtitle: l10n.actualTimeHint,
          icon: Icons.access_time,
          value: settings.actualTime,
          onChanged: settings.setActualTime,
        ),
      ],
    ),
  ];
}

/// The Audio page as the Preferences dialog lists it.
PreferencesPageSpec audioPageSpec({required PlaybackSettings settings}) =>
    PreferencesPageSpec(
      page: audioPage,
      title: (localizations) => lookupPlaybackPreferencesLocalizations(
        Locale(localizations.localeName.split("_").first),
      ).audio,
      icon: Icons.volume_up_outlined,
      builder: (context, {required active}) => AudioPage(settings: settings),
    );

/// Preferences > Audio: whether podcasts and audiobooks pick up where they
/// were left off without asking, whether tracks crossfade into each other,
/// whether changing the speed keeps the pitch, whether the time display
/// counts down, and whether it counts real seconds.
class AudioPage extends StatelessWidget {
  const AudioPage({required this.settings, super.key});

  final PlaybackSettings settings;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = lookupPlaybackPreferencesLocalizations(
      Locale(localizations.localeName.split("_").first),
    );
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => PreferencesGroupsPage(
        icon: Icons.volume_up_outlined,
        title: l10n.audio,
        hint: localizations.audioPreferencesHint,
        groups: audioPreferences(
          settings: settings,
          localizations: localizations,
        ),
      ),
    );
  }
}
