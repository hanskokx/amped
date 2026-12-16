import "package:amped_l10n/amped_l10n.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:material_ui/material_ui.dart";

import "../contracts/playback_settings.dart";

/// The Audio page of the Preferences dialog.
const PreferencesPage audioPage = PreferencesPage("audio");

/// The Audio page's groups: whether podcasts and audiobooks pick up where
/// they were left off without asking, and how playback goes on between
/// tracks. The app composes them into the page; both platforms render them.
List<PreferenceGroup> audioPreferences({
  required PlaybackSettings settings,
  required AppLocalizations localizations,
}) => [
  PreferenceGroup(
    id: "audiobooksAndPodcasts",
    title: localizations.audiobooksAndPodcasts,
    icon: Icons.headphones_outlined,
    items: [
      PreferenceToggle(
        id: "autoResume",
        label: localizations.autoResume,
        subtitle: localizations.autoResumeHint,
        icon: Icons.restore,
        value: settings.autoResume,
        onChanged: settings.setAutoResume,
      ),
    ],
  ),
  PreferenceGroup(
    id: "playback",
    title: localizations.playbackPreferences,
    icon: Icons.play_circle_outline,
    items: [
      PreferenceToggle(
        id: "crossfade",
        label: localizations.crossfade,
        subtitle: localizations.crossfadeHint,
        icon: Icons.blur_on,
        value: settings.crossfade,
        onChanged: settings.setCrossfade,
      ),
      PreferenceToggle(
        id: "timeRemaining",
        label: localizations.timeRemaining,
        subtitle: localizations.timeRemainingHint,
        icon: Icons.timer_outlined,
        value: settings.timeRemaining,
        onChanged: settings.setTimeRemaining,
      ),
    ],
  ),
];

/// Preferences > Audio: whether podcasts and audiobooks pick up where they
/// were left off without asking, whether tracks crossfade into each other,
/// and whether the time display counts down.
class AudioPage extends StatelessWidget {
  const AudioPage({required this.settings, super.key});

  final PlaybackSettings settings;

  /// The page as the Preferences dialog lists it.
  static PreferencesPageSpec spec({required PlaybackSettings settings}) =>
      PreferencesPageSpec(
        page: audioPage,
        title: (localizations) => localizations.audio,
        icon: Icons.volume_up_outlined,
        builder: (context, {required active}) => AudioPage(settings: settings),
      );

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => PreferencesGroupsPage(
        icon: Icons.volume_up_outlined,
        title: localizations.audio,
        hint: localizations.audioPreferencesHint,
        groups: audioPreferences(
          settings: settings,
          localizations: localizations,
        ),
      ),
    );
  }
}
