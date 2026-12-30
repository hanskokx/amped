import "package:amped_playlist/amped_playlist.dart";

import "equalizer_control.dart";
import "loading_notice.dart";
import "play_order.dart";
import "playback_clock.dart";
import "playback_options.dart";
import "playback_outputs.dart";
import "playback_transport.dart";
import "progress_tracker.dart";
import "track_opener.dart";
import "track_starter.dart";
import "track_titles.dart";
import "unplayable_tracks.dart";
import "volume_control.dart";
import "window_layout.dart";

/// The parts a player is made of, so that it is handed them in one argument.
final class PlayerParts {
  /// Holds parts that were built to work on each other.
  const PlayerParts({
    required this.playlist,
    required this.outputs,
    required this.volumeControl,
    required this.clock,
    required this.order,
    required this.titles,
    required this.equalizer,
    required this.starter,
    required this.unplayable,
    required this.progress,
    required this.options,
    required this.layout,
    required this.opener,
    required this.loading,
    required this.transport,
  });

  /// The tracks to play.
  final Playlist playlist;

  /// The engines here, and the device a track is cast to.
  final PlaybackOutputs outputs;

  /// The volume, here and on the device.
  final VolumeControl volumeControl;

  /// Where the playback is in the track.
  final PlaybackClock clock;

  /// Which track comes next.
  final PlayOrder order;

  /// What the main window calls the track.
  final TrackTitles titles;

  /// The equalizer's sliders and switches.
  final EqualizerControl equalizer;

  /// Starts one entry.
  final TrackStarter starter;

  /// What becomes of a track that can't be played.
  final UnplayableTracks unplayable;

  /// Where the user is in a track, and what counts as played.
  final ProgressTracker progress;

  /// How playback behaves.
  final PlaybackOptions options;

  /// Which windows are open, shaded and on top.
  final WindowLayout layout;

  /// Opens an entry, wherever it is.
  final TrackOpener opener;

  /// Whether a track is still loading.
  final LoadingNotice loading;

  /// Plays, pauses and stops, and moves between tracks.
  final PlaybackTransport transport;
}
