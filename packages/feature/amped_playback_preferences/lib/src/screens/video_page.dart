import "package:amped_l10n/amped_l10n.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:material_ui/material_ui.dart";

import "../contracts/video_settings.dart";
import "../generated/playback_preferences_localizations.dart";

/// The Video page of the Preferences dialog.
const PreferencesPage videoPage = PreferencesPage("video");

/// The Video page's groups: whether a video picks up where it was left off
/// without asking, and when the Video window opens and closes by itself. The
/// app composes them into the page; both platforms would render them, though
/// only the desktop has a Video window.
List<PreferenceGroup> videoPreferences({
  required VideoSettings settings,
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
      id: "playback",
      title: l10n.playbackPreferences,
      icon: Icons.play_circle_outline,
      items: [
        PreferenceToggle(
          id: "videoAutoResume",
          label: localizations.videoAutoResume,
          subtitle: l10n.autoResumeHint,
          icon: Icons.restore,
          value: settings.videoAutoResume,
          onChanged: settings.setVideoAutoResume,
        ),
      ],
    ),
    PreferenceGroup(
      id: "window",
      title: localizations.window,
      icon: Icons.window,
      items: [
        PreferenceToggle(
          id: "videoAutoOpen",
          label: l10n.videoAutoOpen,
          icon: Icons.open_in_new,
          value: settings.videoAutoOpen,
          onChanged: settings.setVideoAutoOpen,
        ),
        PreferenceToggle(
          id: "videoAutoClose",
          label: l10n.videoAutoClose,
          icon: Icons.close_fullscreen,
          value: settings.videoAutoClose,
          onChanged: settings.setVideoAutoClose,
        ),
        PreferenceToggle(
          id: "videoStopOnClose",
          label: l10n.videoStopOnClose,
          subtitle: l10n.videoStopOnCloseHint,
          icon: Icons.stop_circle_outlined,
          value: settings.videoStopOnClose,
          onChanged: settings.setVideoStopOnClose,
        ),
      ],
    ),
  ];
}

/// Preferences > Video (`options_video.cpp`): whether a video picks up where
/// it was left off without asking, when the Video window opens and closes by
/// itself, and whether closing it stops the video.
class VideoPage extends StatelessWidget {
  const VideoPage({required this.settings, super.key});

  final VideoSettings settings;

  /// The page as the Preferences dialog lists it.
  static PreferencesPageSpec spec({required VideoSettings settings}) =>
      PreferencesPageSpec(
        page: videoPage,
        title: (localizations) => localizations.video,
        icon: Icons.movie_outlined,
        builder: (context, {required active}) => VideoPage(settings: settings),
      );

  @override
  Widget build(BuildContext context) {
    return Localizations.override(
      context: context,
      delegates: const [PlaybackPreferencesLocalizations.delegate],
      child: Builder(
        builder: (context) {
          final localizations = AppLocalizations.of(context);
          final l10n = PlaybackPreferencesLocalizations.of(context);
          return ListenableBuilder(
            listenable: settings,
            builder: (context, _) => PreferencesGroupsPage(
              icon: Icons.movie_outlined,
              title: localizations.video,
              hint: l10n.videoPreferencesHint,
              groups: videoPreferences(
                settings: settings,
                localizations: localizations,
              ),
            ),
          );
        },
      ),
    );
  }
}
