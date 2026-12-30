import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";

import "audio_engine.dart";
import "eq_presets.dart";
import "equalizer_control.dart";
import "loading_notice.dart";
import "play_order.dart";
import "play_requests.dart";
import "playback_clock.dart";
import "playback_options.dart";
import "playback_outputs.dart";
import "playback_transport.dart";
import "player_parts.dart";
import "player_state.dart";
import "progress_tracker.dart";
import "subtitle_loader.dart";
import "track_opener.dart";
import "track_starter.dart";
import "track_titles.dart";
import "unplayable_tracks.dart";
import "video_engine.dart";
import "volume_control.dart";
import "window_layout.dart";
import "window_layout_state.dart";
import "window_layout_store.dart";

/// Builds the player: the one place that knows how its parts fit together.
abstract final class PlayerAssembly {
  /// A player made of [parts] with the same arguments.
  static PlayerState create({
    required KeyValueStore store,
    WindowLayoutState layout = const WindowLayoutState(),
    AudioEngine? engine,
    VideoEngine? video,
    Playlist? playlist,
    RemoteFiles? remoteFiles,
  }) => PlayerState(
    parts(
      store: store,
      layout: layout,
      engine: engine,
      video: video,
      playlist: playlist,
      remoteFiles: remoteFiles,
    ),
  );

  /// The parts of a player that keeps its settings in [store] and starts with
  /// the windows as in [layout]. Without [video], video files do not play.
  static PlayerParts parts({
    required KeyValueStore store,
    WindowLayoutState layout = const WindowLayoutState(),
    AudioEngine? engine,
    VideoEngine? video,
    Playlist? playlist,
    RemoteFiles? remoteFiles,
  }) {
    final tracks = playlist ?? Playlist();
    final files = remoteFiles ?? RemoteFiles.shared;
    final options = PlaybackOptions(store: store);
    final windows = WindowLayout(
      store: WindowLayoutStore(store: store),
      initial: layout,
    );
    final outputs = PlaybackOutputs(
      audio: engine ?? AudioEngine(),
      video: video,
    );
    final requests = PlayRequests();
    late final TrackStarter starter;
    // The hooks are set after the player is built, so they are read at the
    // call.
    final opener = TrackOpener(
      remoteFiles: files,
      resolveShare: (location) async =>
          await SourceLocation.shareResolver?.call(location),
      signIn:
          (
            location,
            error, {
            required isWanted,
            required onChecking,
          }) async {
            final answer =
                await SourceLocation.shareSignIn?.call(
                  location,
                  error,
                  isWanted: isWanted,
                  onChecking: onChecking,
                ) ??
                ShareSignIn.unavailable;
            return isWanted() ? starter.signInAnswered(answer) : answer;
          },
      resolveSource: SourceLocation.resolve,
      video: video,
    );
    final equalizer = EqualizerControl(
      store: store,
      engine: outputs.audio,
      presets: EqPresets(store),
      playlist: tracks,
    );
    final volume = VolumeControl(outputs: outputs);
    final progress = ProgressTracker(
      playlist: tracks,
      outputs: outputs,
      requests: requests,
    );
    starter = TrackStarter(
      playlist: tracks,
      opener: opener,
      subtitles: SubtitleLoader(remoteFiles: files),
      equalizer: equalizer,
      outputs: outputs,
      volume: volume,
      requests: requests,
      progress: progress,
    );
    final unplayable = UnplayableTracks(playlist: tracks);
    final clock = PlaybackClock(playlist: tracks, outputs: outputs);
    final order = PlayOrder(playlist: tracks);
    return PlayerParts(
      playlist: tracks,
      outputs: outputs,
      volumeControl: volume,
      clock: clock,
      order: order,
      titles: TrackTitles(
        playlist: tracks,
        streamInfo: outputs.audio.streamInfo,
      ),
      equalizer: equalizer,
      starter: starter,
      unplayable: unplayable,
      progress: progress,
      options: options,
      layout: windows,
      opener: opener,
      loading: LoadingNotice(
        outputs: outputs,
        buffering: opener.buffering,
        checkingLogin: opener.checkingLogin,
      ),
      transport: PlaybackTransport(
        playlist: tracks,
        outputs: outputs,
        requests: requests,
        clock: clock,
        order: order,
        starter: starter,
        opener: opener,
        unplayable: unplayable,
        progress: progress,
        volume: volume,
        equalizer: equalizer,
        options: options,
        layout: windows,
      ),
    );
  }
}
