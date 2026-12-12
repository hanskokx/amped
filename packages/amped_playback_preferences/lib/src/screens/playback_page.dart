import "package:amped_l10n/amped_l10n.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:material_ui/material_ui.dart";

import "../contracts/playback_settings.dart";

/// The Playback page of the Preferences dialog.
const PreferencesPage playbackPreferences = PreferencesPage("playback");

/// Preferences > Playback: whether podcasts and audiobooks pick up where they
/// were left off without asking.
class PlaybackPage extends StatelessWidget {
  const PlaybackPage({required this.settings, super.key});

  final PlaybackSettings settings;

  /// The page as the Preferences dialog lists it.
  static PreferencesPageSpec spec({required PlaybackSettings settings}) =>
      PreferencesPageSpec(
        page: playbackPreferences,
        title: (localizations) => localizations.playbackPreferences,
        icon: Icons.play_circle_outline,
        builder: (context, {required active}) =>
            PlaybackPage(settings: settings),
      );

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(12),
        children: [
          PreferencesGroup(
            icon: Icons.play_circle_outline,
            title: localizations.playbackPreferences,
            child: SwitchListTile(
              secondary: const Icon(Icons.restore),
              value: settings.autoResume,
              title: Text(localizations.autoResume),
              subtitle: Text(localizations.autoResumeHint),
              onChanged: settings.setAutoResume,
            ),
          ),
        ],
      ),
    );
  }
}
