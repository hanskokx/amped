import "package:amped_l10n/amped_l10n.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:material_ui/material_ui.dart";

import "../../../../player/player_state.dart";

/// The Playback page of the Preferences dialog.
const PreferencesPage playbackPreferences = PreferencesPage("playback");

/// Preferences > Playback: whether podcasts and audiobooks pick up where they
/// were left off without asking.
class PlaybackPage extends StatelessWidget {
  const PlaybackPage({required this.player, super.key});

  final PlayerState player;

  /// The page as the Preferences dialog lists it.
  static PreferencesPageSpec spec({required PlayerState player}) =>
      PreferencesPageSpec(
        page: playbackPreferences,
        title: (localizations) => localizations.playbackPreferences,
        builder: (context, {required active}) => PlaybackPage(player: player),
      );

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(12),
        children: [
          PrefsHeading(
            icon: Icons.play_circle_outline,
            text: localizations.playbackPreferences,
          ),
          const SizedBox(height: 12),
          PrefsToggle(
            icon: Icons.restore,
            value: player.autoResume,
            title: localizations.autoResume,
            subtitle: localizations.autoResumeHint,
            onChanged: player.setAutoResume,
          ),
        ],
      ),
    );
  }
}
