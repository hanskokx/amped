import "package:amped_l10n/amped_l10n.dart";
import "package:material_ui/material_ui.dart";

import "../../../../player/player_state.dart";

/// Preferences > Playback: whether podcasts and audiobooks pick up where they
/// were left off without asking.
class PlaybackPage extends StatelessWidget {
  const PlaybackPage({required this.player, super.key});

  final PlayerState player;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text(
            localizations.playbackPreferences,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          CheckboxListTile(
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            value: player.autoResume,
            title: Text(localizations.autoResume),
            subtitle: Text(localizations.autoResumeHint),
            onChanged: (value) => player.setAutoResume(value ?? true),
          ),
        ],
      ),
    );
  }
}
