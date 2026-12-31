// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'playback_preferences_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class PlaybackPreferencesLocalizationsEn
    extends PlaybackPreferencesLocalizations {
  PlaybackPreferencesLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get autoResumeHint =>
      'When off, Amped asks before continuing where you left off.';

  @override
  String get audiobooksAndPodcasts => 'Audiobooks and Podcasts';

  @override
  String get playbackPreferences => 'Playback';

  @override
  String get videoAutoOpen => 'Show the video window when a video starts';

  @override
  String get videoAutoClose => 'Hide the video window when the video stops';

  @override
  String get videoStopOnClose =>
      'Stop playback when the video window is closed';

  @override
  String get videoStopOnCloseHint =>
      'Hold Shift while closing the window to keep playing.';

  @override
  String get crossfadeHint =>
      'The end of one track fades out as the next fades in, with no gap between them.';

  @override
  String get timeRemainingHint =>
      'Shows how much of the track is left, counting down, instead of how much has played.';

  @override
  String get keepPitchHint =>
      'When off, faster speeds raise the pitch and slower speeds lower it.';

  @override
  String get actualTimeHint =>
      'Counts the real seconds a track takes at the current speed, instead of the track\'s own seconds.';

  @override
  String get videoPreferencesHint =>
      'How video starts, resumes and plays back.';

  @override
  String get audio => 'Audio';
}
