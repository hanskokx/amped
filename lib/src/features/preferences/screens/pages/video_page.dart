import "package:amped_l10n/amped_l10n.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:material_ui/material_ui.dart";

import "../../../../player/player_state.dart";

/// The Video page of the Preferences dialog.
const PreferencesPage videoPreferences = PreferencesPage("video");

/// Preferences > Plug-ins > Video (`options_video.cpp`): when the Video
/// window opens and closes by itself, and whether closing it stops the video.
class VideoPage extends StatelessWidget {
  const VideoPage({required this.player, super.key});

  final PlayerState player;

  /// The page as the Preferences dialog lists it.
  static PreferencesPageSpec spec({required PlayerState player}) =>
      PreferencesPageSpec(
        page: videoPreferences,
        title: (localizations) => localizations.video,
        builder: (context, {required active}) => VideoPage(player: player),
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
            icon: Icons.videocam_outlined,
            text: localizations.video,
          ),
          const SizedBox(height: 12),
          PrefsToggle(
            icon: Icons.open_in_new,
            value: player.videoAutoOpen,
            title: localizations.videoAutoOpen,
            onChanged: player.setVideoAutoOpen,
          ),
          PrefsToggle(
            icon: Icons.close_fullscreen,
            value: player.videoAutoClose,
            title: localizations.videoAutoClose,
            onChanged: player.setVideoAutoClose,
          ),
          PrefsToggle(
            icon: Icons.stop_circle_outlined,
            value: player.videoStopOnClose,
            title: localizations.videoStopOnClose,
            subtitle: localizations.videoStopOnCloseHint,
            onChanged: player.setVideoStopOnClose,
          ),
        ],
      ),
    );
  }
}
