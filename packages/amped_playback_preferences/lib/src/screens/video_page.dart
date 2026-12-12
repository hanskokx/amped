import "package:amped_l10n/amped_l10n.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:material_ui/material_ui.dart";

import "../contracts/video_settings.dart";

/// The Video page of the Preferences dialog.
const PreferencesPage videoPreferences = PreferencesPage("video");

/// Preferences > Plug-ins > Video (`options_video.cpp`): when the Video
/// window opens and closes by itself, and whether closing it stops the video.
class VideoPage extends StatelessWidget {
  const VideoPage({required this.settings, super.key});

  final VideoSettings settings;

  /// The page as the Preferences dialog lists it.
  static PreferencesPageSpec spec({required VideoSettings settings}) =>
      PreferencesPageSpec(
        page: videoPreferences,
        title: (localizations) => localizations.video,
        icon: Icons.movie_outlined,
        builder: (context, {required active}) => VideoPage(settings: settings),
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
            icon: Icons.videocam_outlined,
            title: localizations.video,
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.open_in_new),
                  value: settings.videoAutoOpen,
                  title: Text(localizations.videoAutoOpen),
                  onChanged: settings.setVideoAutoOpen,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.close_fullscreen),
                  value: settings.videoAutoClose,
                  title: Text(localizations.videoAutoClose),
                  onChanged: settings.setVideoAutoClose,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.stop_circle_outlined),
                  value: settings.videoStopOnClose,
                  title: Text(localizations.videoStopOnClose),
                  subtitle: Text(localizations.videoStopOnCloseHint),
                  onChanged: settings.setVideoStopOnClose,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
