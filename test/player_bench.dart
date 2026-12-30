import "dart:async";

import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped/src/player/subtitle_files.dart";
import "package:amped/src/player/video_engine.dart";
import "package:amped_downloads/amped_downloads.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:flutter/widgets.dart";

/// What a listener of the player sees when it is told of a change.
typedef Seen = ({
  bool playing,
  bool paused,
  int playIcon,
  int position,
  int elapsedSec,
});

/// A place where the player waits while it starts a track.
enum Wait {
  tags,
  shareResolver,
  resolver,
  fetch,
  stream,
  neighbours,
  extract,
  audioStop,
  audioPlay,
  videoPlay,
}

/// A [PlayerState] on engines, a playlist, a share and a device that make no
/// sound, touch no file and no network, and write down what they are asked.
///
/// Its tracks are addresses, so no tags are read in the background and every
/// notification comes from the player's own steps.
class PlayerBench {
  /// Starts a player with no tracks.
  PlayerBench() {
    playlist = BenchPlaylist(this);
    audio = BenchAudio(this);
    video = BenchVideo(this);
    remote = BenchRemote(this);
    player = PlayerAssembly.create(
      store: store,
      engine: audio,
      video: video,
      playlist: playlist,
      remoteFiles: remote,
    )..addListener(() => seen.add(now));
  }

  /// The length of every track.
  static const Duration length = Duration(seconds: 100);

  final MemoryKeyValueStore store = MemoryKeyValueStore();
  late final BenchPlaylist playlist;
  late final BenchAudio audio;
  late final BenchVideo video;
  late final BenchRemote remote;
  late final PlayerState player;

  /// What the listeners saw, one for each notification.
  final List<Seen> seen = [];

  /// What the player shows now.
  Seen get now => (
    playing: player.playing,
    paused: player.paused,
    playIcon: player.playIcon,
    position: player.position,
    elapsedSec: player.elapsedSec,
  );

  /// Addresses that no engine can play.
  final Set<String> unplayable = {};

  Wait? _heldAt;
  Completer<void>? _held;
  int _passes = 0;

  /// Whether the player has come to the wait that [hold] named.
  bool reached = false;

  /// The seeks and pauses the engines were asked for, in order.
  final List<String> steps = [];

  /// Every wait the player has come to, in order.
  final List<Wait> waits = [];

  /// Has the next call of [wait] not return until [release]; the first [after]
  /// calls pass.
  void hold(Wait wait, {int after = 0}) {
    _heldAt = wait;
    _held = Completer();
    _passes = after;
    reached = false;
  }

  /// Lets the held call go on, failing with [error] if there is one.
  void release([Object? error]) =>
      error == null ? _held!.complete() : _held!.completeError(error);

  /// Called by the fakes where the player waits for them.
  Future<void> pass(Wait wait) async {
    waits.add(wait);
    if (_heldAt != wait || _passes-- > 0) return;
    _heldAt = null;
    reached = true;
    await _held!.future;
  }

  /// Sets the hooks of [SourceLocation]: items of the source "nas" are on a
  /// share, and those of any other source on a media server.
  void useSources() {
    SourceLocation.shareResolver = (location) async {
      await pass(Wait.shareResolver);
      final source = SourceLocation.parse(location)!;
      return source.sourceId == "nas"
          ? "smb://nas/Music/${source.itemId}"
          : null;
    };
    SourceLocation.resolver = (location) async {
      await pass(Wait.resolver);
      return "https://server.test/${SourceLocation.parse(location)!.itemId}";
    };
  }

  /// Clears what [useSources] and a test have set.
  static void clearSources() {
    SourceLocation.shareResolver = null;
    SourceLocation.resolver = null;
    SourceLocation.shareSignIn = null;
  }
}

/// A playlist whose tag reads can be held, and that counts its disposals.
class BenchPlaylist extends Playlist {
  BenchPlaylist(this._bench);

  final PlayerBench _bench;
  int disposals = 0;

  @override
  Future<void> tagsRead(PlaylistEntry entry) => _bench.pass(Wait.tags);

  @override
  void dispose() {
    disposals++;
    super.dispose();
  }
}

/// The audio engine of a [PlayerBench].
class BenchAudio extends AudioEngine {
  BenchAudio(this._bench);

  final PlayerBench _bench;
  final List<String> played = [];

  /// The volume each track in [played] started with.
  final List<double> startVolumes = [];
  final List<double> volumes = [];
  final List<Duration> seeks = [];
  final List<bool> pauses = [];
  int stops = 0;
  int disposals = 0;

  /// Ends the track that was started last.
  late VoidCallback finish;

  /// The length told of a track: none for a station.
  Duration length = PlayerBench.length;
  Duration at = Duration.zero;

  @override
  Future<Duration?> play(
    String location, {
    required double volume,
    required double speed,
    required VoidCallback onFinished,
    Duration? crossfade,
  }) async {
    played.add(location);
    startVolumes.add(volume);
    finish = onFinished;
    await _bench.pass(Wait.audioPlay);
    return _bench.unplayable.contains(location) ? null : length;
  }

  @override
  Duration get position => at;

  @override
  void setVolume(double volume) => volumes.add(volume);

  @override
  void setPaused(bool paused) {
    pauses.add(paused);
    _bench.steps.add("audio paused $paused");
  }

  @override
  void seek(Duration position) {
    seeks.add(position);
    _bench.steps.add("audio seek ${position.inSeconds}");
  }

  @override
  Future<void> stop() {
    stops++;
    at = Duration.zero;
    return _bench.pass(Wait.audioStop);
  }

  @override
  void dispose() {
    disposals++;
    super.dispose();
  }
}

/// The video engine of a [PlayerBench].
class BenchVideo extends VideoEngine {
  BenchVideo(this._bench);

  final PlayerBench _bench;
  final List<String> played = [];
  final List<String> extracted = [];
  final List<String> subtitleFiles = [];
  final List<double> volumes = [];
  final List<Duration> seeks = [];
  final List<bool> pauses = [];
  int stops = 0;
  int disposals = 0;

  @override
  bool active = false;

  @override
  Size? get videoSize => null;

  @override
  final ValueNotifier<int?> textureId = ValueNotifier(null);

  @override
  Duration position = Duration.zero;

  @override
  Future<String?> extractAudio(String location) async {
    extracted.add(location);
    await _bench.pass(Wait.extract);
    return _bench.unplayable.contains(location) ? null : "$location.wav";
  }

  @override
  Future<Duration?> play(
    String location, {
    required double volume,
    required double speed,
    required VoidCallback onFinished,
  }) async {
    played.add(location);
    active = true;
    await _bench.pass(Wait.videoPlay);
    return _bench.unplayable.contains(location) ? null : PlayerBench.length;
  }

  @override
  Future<void> addSubtitleFiles(List<SubtitleFile> files) async =>
      subtitleFiles.addAll([for (final file in files) file.location]);

  @override
  void setVolume(double volume) => volumes.add(volume);

  @override
  void setSpeed(double speed) {}

  @override
  void setPaused(bool paused) {
    pauses.add(paused);
    _bench.steps.add("video paused $paused");
  }

  @override
  void seek(Duration position) {
    seeks.add(position);
    _bench.steps.add("video seek ${position.inSeconds}");
  }

  @override
  Future<void> stop() async {
    stops++;
    active = false;
    position = Duration.zero;
  }

  @override
  void dispose() {
    disposals++;
    super.dispose();
  }
}

/// The network share of a [PlayerBench].
class BenchRemote extends RemoteFiles {
  BenchRemote(this._bench);

  final PlayerBench _bench;
  final List<String> fetched = [];
  final List<String> listed = [];

  /// The names of the files beside every file.
  List<String> beside = [];

  /// Reports how the copy asked for last is coming along.
  void Function(RemoteProgress progress)? onProgress;

  String _name(String location) => RemoteLocation.tryParse(location)!.name;

  @override
  Future<String> fetch(
    String location, {
    void Function(RemoteProgress progress)? onProgress,
    bool ask = true,
  }) async {
    fetched.add(location);
    this.onProgress = onProgress;
    await _bench.pass(Wait.fetch);
    return "/copy/${_name(location)}";
  }

  @override
  Future<String> stream(String location, {bool ask = true}) async {
    await _bench.pass(Wait.stream);
    return "http://127.0.0.1/0/${_name(location)}";
  }

  @override
  Future<List<MapEntry<String, String>>> neighbours(
    String location,
    List<String> subfolders, {
    bool ask = true,
  }) async {
    listed.add(location);
    await _bench.pass(Wait.neighbours);
    final remote = RemoteLocation.tryParse(location)!;
    return [for (final name in beside) MapEntry(name, remote.sibling(name))];
  }
}

/// A device that plays what is cast, and writes down what it is told.
class BenchDevice extends VideoCast {
  final List<String> calls = [];

  @override
  bool active = true;

  @override
  bool paused = false;

  @override
  Duration position = Duration.zero;

  /// The device's own level, 0..1.
  @override
  double? volume;

  /// Tells the listeners of a change, as the device does.
  void report() => notifyListeners();

  @override
  void hold() => calls.add("hold");

  @override
  void setPaused(bool paused) => calls.add("paused $paused");

  @override
  void seek(Duration position) => calls.add("seek ${position.inSeconds}");

  @override
  void setVolume(double volume) => calls.add("volume");

  @override
  Future<void> stop({bool silent = false}) async {
    calls.add(silent ? "stop silently" : "stop");
    active = false;
    position = Duration.zero;
  }
}

/// Downloads with a finished copy of the track at [location], and no other.
class BenchDownloads extends ChangeNotifier implements DownloadService {
  BenchDownloads(this.location);

  final String location;

  @override
  String? localPathOf(String asked) =>
      asked == location ? "/copy/download.mp3" : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
