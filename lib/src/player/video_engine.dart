import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:ui" as ui;

import "package:amped_logging/amped_logging.dart";
import "package:flutter/foundation.dart";
import "package:flutter/widgets.dart";
import "package:media_kit/media_kit.dart";
// media_kit keeps its content address cache to itself.
// ignore: implementation_imports
import "package:media_kit/src/player/native/utils/android_content_uri_provider.dart";
import "package:media_kit_video/media_kit_video.dart";

import "subtitle_files.dart";

/// Plays video files, picture and sound, so a large file starts at once and
/// seeking, the length and the picture's sync are the player's own. The
/// price is that a video's sound does not pass through SoLoud: the
/// equalizer, the visualizations and crossfading do not apply to it.
///
/// [extractAudio] is the other use: it decodes the sound of audio formats
/// SoLoud cannot read to a file SoLoud plays.
///
/// It notifies when a video starts or stops and when its size is known.
abstract class VideoEngine extends ChangeNotifier {
  /// Whether a video is loaded (`video_isVideoPlaying`).
  bool get active;

  /// The loaded video's size in pixels, once known.
  Size? get videoSize;

  /// The texture the picture is drawn to, once there is one.
  ValueListenable<int?> get textureId;

  /// The picture to draw, from an engine with no texture to draw to.
  ValueListenable<ui.Image?> get picture => _noPicture;

  static final ValueNotifier<ui.Image?> _noPicture = ValueNotifier(null);

  /// Writes [location]'s sound to a file SoLoud can play and returns its
  /// path, or `null` when the file could not be read. A video with no sound
  /// gets silence of its own length. A later call, or [stop], abandons one
  /// still running (which then returns `null`).
  Future<String?> extractAudio(String location);

  /// Plays [location] from the start, replacing the video that was loaded,
  /// and calls [onFinished] when it ends by itself. [volume] is 0..1 and
  /// [speed] the playback rate (1 is normal). Returns the length (zero when the
  /// container does not say), or `null` when the file could not be played.
  Future<Duration?> play(
    String location, {
    required double volume,
    required double speed,
    required VoidCallback onFinished,
  });

  /// The playback position; zero when no video is loaded.
  Duration get position;

  void setPaused(bool paused);

  void seek(Duration position);

  /// [volume] is 0..1.
  void setVolume(double volume);

  /// [speed] is the playback rate, 1 being normal.
  void setSpeed(double speed);

  /// Unloads the video.
  Future<void> stop();

  /// The subtitle tracks of the loaded video; empty when it has none (or
  /// the engine cannot show subtitles). Notifies when they become known.
  List<TrackOption> get subtitles => const [];

  /// The [TrackOption.id] shown, or `null` when subtitles are off.
  String? get subtitleId => null;

  /// Shows the subtitle track [id], or none for `null`.
  void selectSubtitle(String? id) {}

  /// The subtitle line for the app to draw over the picture, empty for none:
  /// one the engine cannot draw itself.
  ValueListenable<String> get drawnSubtitle => _noLine;

  static final ValueNotifier<String> _noLine = ValueNotifier("");

  /// Adds subtitle files from beside the video as tracks of the loaded
  /// video. The [SubtitleFile.location]s are files on this machine.
  Future<void> addSubtitleFiles(List<SubtitleFile> files) async {}

  /// The chapters of the loaded video; empty when it has none.
  List<VideoChapter> get chapters => const [];

  /// The audio tracks of the loaded video; empty when unknown.
  List<TrackOption> get audioTracks => const [];

  /// The [TrackOption.id] playing.
  String? get audioId => null;

  /// Plays the audio track [id].
  void selectAudio(String id) {}

  /// The picture on screen as a JPEG, or `null` when there is none.
  Future<Uint8List?> screenshot() async => null;
}

/// A chapter of a video.
@immutable
class VideoChapter {
  const VideoChapter({required this.time, this.title});

  /// Where the chapter starts.
  final Duration time;

  final String? title;

  /// The chapters in mpv's `chapter-list` ([json], `[{"title": "...",
  /// "time": 12.5}, ...]`), in time order; empty when it can't be read.
  static List<VideoChapter> parse(String json) {
    try {
      final list = jsonDecode(json);
      if (list is! List) return const [];
      final chapters = <VideoChapter>[
        for (final item in list)
          if (item is Map && item["time"] is num)
            VideoChapter(
              time: Duration(
                milliseconds: ((item["time"] as num) * 1000).round(),
              ),
              title:
                  item["title"] is String &&
                      (item["title"] as String).isNotEmpty
                  ? item["title"] as String
                  : null,
            ),
      ]..sort((a, b) => a.time.compareTo(b.time));
      return chapters;
    } on FormatException {
      return const [];
    }
  }
}

/// A subtitle or audio track of a video, to choose from.
@immutable
class TrackOption {
  const TrackOption({
    required this.id,
    this.title,
    this.language,
    this.supported = true,
  });

  /// What [VideoEngine.selectSubtitle] or [VideoEngine.selectAudio] takes.
  final String id;

  /// The track's own name, when the file gives one.
  final String? title;

  /// The track's language code, when the file gives one.
  final String? language;

  /// Whether the player can show the track.
  final bool supported;

  /// A name to list the track by; [fallback] when the file says nothing.
  String label(String fallback) {
    final parts = [
      if (language != null && language!.isNotEmpty) language!,
      if (title != null && title!.isNotEmpty) title!,
    ];
    return parts.isEmpty ? fallback : parts.join(" - ");
  }
}

/// The mpv settings that let libass draw subtitles on Android, where it
/// cannot see the phone's fonts: [systemFont] is copied under [folder] for it
/// to read. Empty when there is no such font. Text in a script the font lacks
/// is not drawn.
@visibleForTesting
Future<Map<String, String>> subtitleFontProperties(
  Directory folder,
  File systemFont,
) async {
  if (!await systemFont.exists()) return const {};
  final fonts = Directory("${folder.path}${Platform.pathSeparator}subfonts");
  await fonts.create(recursive: true);
  final copy = File(
    "${fonts.path}${Platform.pathSeparator}Roboto-Regular.ttf",
  );
  if (!await copy.exists()) await systemFont.copy(copy.path);
  return {"sub-fonts-dir": fonts.path, "sub-font": "Roboto"};
}

/// [location] as the player takes it: without the file name an Android
/// content address carries after a `#`.
@visibleForTesting
String playableAddress(
  String location, [
  Map<String, String> moved = const {},
]) {
  if (location.startsWith("content://")) return location.split("#").first;
  if (moved[location] case final now?) return now;
  // A folder that moved, named with a closing slash.
  for (final MapEntry(:key, :value) in moved.entries) {
    if (key.endsWith("/") && location.startsWith(key)) {
      return "$value${location.substring(key.length)}";
    }
  }
  return location;
}

/// libass on Android has the one font it was given and falls back to no
/// other, so from the first line with a script that font lacks, the app draws
/// the track, its text having every font of the phone.
@visibleForTesting
class SubtitleDrawing {
  SubtitleDrawing({required this.setLibassVisible});

  final void Function(bool visible) setLibassVisible;

  /// The line for the app to draw, empty for none.
  final ValueNotifier<String> drawn = ValueNotifier("");

  bool _drawing = false;

  void line(String text) {
    if (!_drawing && !needsDrawnSubtitle(text)) return;
    _drawing = true;
    // With every line: choosing a track shows libass again.
    if (text.isNotEmpty) setLibassVisible(false);
    drawn.value = text;
  }

  /// Leaves the drawing to libass again, for another file or track.
  void stop() {
    if (!_drawing) return;
    _drawing = false;
    drawn.value = "";
    setLibassVisible(true);
  }
}

/// Whether [text] has characters outside the Latin, Greek and Cyrillic that
/// the font given to libass on Android draws.
@visibleForTesting
bool needsDrawnSubtitle(String text) => _beyondRoboto.hasMatch(text);

final RegExp _beyondRoboto = RegExp(
  r"[^\u0000-\u052F\u1E00-\u20CF\u2100-\u214F]",
);

/// What to do about an error while playing.
enum DecoderAnswer { retry, ignore, fail }

/// Some phones offer a hardware decoder that then fails to start on a file
/// (MPEG-4 is one); software decoding plays it.
@visibleForTesting
class DecoderFallback {
  DecoderFallback({this.canRetry = true});

  /// Whether a failed decoder is tried again at all.
  final bool canRetry;

  static final RegExp _startFailure = RegExp(
    "could not open codec",
    caseSensitive: false,
  );

  bool _retried = false;
  bool _reopening = false;

  DecoderAnswer answer(String error) {
    if (!canRetry || !_startFailure.hasMatch(error)) return DecoderAnswer.fail;
    if (_reopening) return DecoderAnswer.ignore;
    if (_retried) return DecoderAnswer.fail;
    _retried = _reopening = true;
    return DecoderAnswer.retry;
  }

  /// The file is open again, so a further failure is the second attempt's.
  void reopened() => _reopening = false;
}

/// The wait for a loaded file's first picture.
class PictureWait {
  final Completer<void> _done = Completer<void>();

  Future<void> get done => _done.future;

  void width(int? width) {
    if ((width ?? 0) > 0) cancel();
  }

  /// A file with sound and no picture stream never has one.
  void tracks({required int video, required int audio}) {
    if (video == 0 && audio > 0) cancel();
  }

  /// Nothing is waited for any more.
  void cancel() {
    if (!_done.isCompleted) _done.complete();
  }
}

/// [VideoEngine] on media_kit (libmpv).
class MediaKitVideoEngine extends VideoEngine {
  Player? _player;
  VideoController? _controller;
  final List<StreamSubscription<Object?>> _subscriptions = [];

  bool _active = false;
  Size? _size;

  /// Bumped by every [open] and [stop], so a superseded load does not
  /// start playing.
  int _request = 0;

  /// The player decoding a file's sound, while [extractAudio] runs.
  Player? _extractor;
  Completer<void>? _extraction;

  /// The sound files written, newest last, by video location.
  final Map<String, String> _audioFiles = {};
  Directory? _audioFolder;

  /// How many sound files are kept: the playing video's and the one
  /// before it (which may still be fading out).
  static const int _keptAudioFiles = 2;

  @override
  bool get active => _active;

  @override
  Future<Uint8List?> screenshot() async {
    if (!_active) return null;
    try {
      return await _player?.screenshot();
    } on Object {
      return null;
    }
  }

  @override
  Size? get videoSize => _size;

  @override
  final ValueNotifier<int?> textureId = ValueNotifier(null);

  static bool _initialized = false;

  static void _ensureInitialized() {
    if (_initialized) return;
    MediaKit.ensureInitialized();
    _initialized = true;
  }

  /// The folder the sound files go in, emptied of an earlier run's.
  Future<Directory> _folder() async {
    final existing = _audioFolder;
    if (existing != null) return existing;
    final folder = Directory(
      "${Directory.systemTemp.path}${Platform.pathSeparator}amped_video",
    );
    try {
      if (await folder.exists()) await folder.delete(recursive: true);
    } on FileSystemException {
      // A file still in use; the rest is gone.
    }
    await folder.create(recursive: true);
    return _audioFolder = folder;
  }

  Future<void> _abandonExtraction() async {
    final extraction = _extraction;
    _extraction = null;
    if (extraction != null && !extraction.isCompleted) extraction.complete();
  }

  @override
  Future<String?> extractAudio(String location) async {
    await _abandonExtraction();
    final cached = _audioFiles.remove(location);
    if (cached != null && File(cached).existsSync()) {
      _audioFiles[location] = cached; // The newest again.
      return cached;
    }
    _ensureInitialized();
    final folder = await _folder();
    final path =
        "${folder.path}${Platform.pathSeparator}"
        "${DateTime.now().microsecondsSinceEpoch}.wav";
    final extraction = Completer<void>();
    _extraction = extraction;
    // The picture is drawn as a bare texture, so mpv (libass) must draw the
    // subtitles into it; the default leaves them to a widget this app lacks.
    final player = Player(
      configuration: const PlayerConfiguration(
        libass: true,
        logLevel: MPVLogLevel.warn,
      ),
    );
    _extractor = player;
    var duration = Duration.zero;
    var failed = false;
    final subscriptions = [
      player.stream.completed.listen((completed) {
        if (completed && !extraction.isCompleted) extraction.complete();
      }),
      player.stream.duration.listen((value) {
        if (value > duration) duration = value;
      }),
      // With no sound to play, the file never completes.
      player.stream.tracks.listen((tracks) {
        bool real(String id) => id != "auto" && id != "no";
        final silent =
            tracks.video.any((track) => real(track.id)) &&
            !tracks.audio.any((track) => real(track.id));
        if (silent && !extraction.isCompleted) extraction.complete();
      }),
      player.stream.error.listen((error) {
        Arcane.log(
          "Could not read the video",
          level: Level.warning,
          module: "VideoEngine",
          metadata: {"location": location, "error": "$error"},
        );
        failed = true;
        if (!extraction.isCompleted) extraction.complete();
      }),
    ];
    try {
      final native = player.platform;
      if (native is! NativePlayer) return null;
      // mpv's file output writes as fast as it decodes. Stereo 16-bit is
      // what every SoLoud build reads.
      await native.setProperty("audio-display", "no");
      await native.setProperty("ao", "pcm");
      await native.setProperty("ao-pcm-file", path);
      await native.setProperty("audio-format", "s16");
      await native.setProperty("audio-channels", "stereo");
      await player.open(Media(location));
      await extraction.future;
      // A soundless video's length may arrive a moment after its tracks.
      for (var i = 0; i < 20 && duration <= Duration.zero && !failed; i++) {
        if (!identical(_extraction, extraction)) break;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    } on Object catch (error) {
      Arcane.log(
        "Could not read the video",
        level: Level.warning,
        module: "VideoEngine",
        metadata: {"location": location, "error": "$error"},
      );
      failed = true;
    } finally {
      for (final subscription in subscriptions) {
        unawaited(subscription.cancel());
      }
      // Closing the output completes the file's header.
      await player.dispose();
      if (identical(_extractor, player)) _extractor = null;
    }
    final file = File(path);
    if (!identical(_extraction, extraction)) {
      // Abandoned for another track.
      _delete(file);
      return null;
    }
    _extraction = null;
    final hasSound = !failed && file.existsSync() && file.lengthSync() > 1024;
    if (!hasSound) {
      if (duration <= Duration.zero) {
        _delete(file);
        return null;
      }
      await writeSilence(file, duration);
    }
    _audioFiles[location] = path;
    while (_audioFiles.length > _keptAudioFiles) {
      _delete(File(_audioFiles.remove(_audioFiles.keys.first)!));
    }
    return path;
  }

  static void _delete(File file) {
    try {
      if (file.existsSync()) file.deleteSync();
    } on FileSystemException {
      // Still open (Windows); the folder is emptied on the next run.
    }
  }

  /// Writes [duration] of silence to [file] as an 8 kHz mono 16-bit WAV.
  @visibleForTesting
  static Future<void> writeSilence(File file, Duration duration) async {
    const sampleRate = 8000;
    final dataLength = duration.inMilliseconds * sampleRate ~/ 1000 * 2;
    final header = ByteData(44)
      ..setUint32(0, 0x52494646) // "RIFF"
      ..setUint32(4, 36 + dataLength, Endian.little)
      ..setUint32(8, 0x57415645) // "WAVE"
      ..setUint32(12, 0x666d7420) // "fmt "
      ..setUint32(16, 16, Endian.little)
      ..setUint16(20, 1, Endian.little) // PCM
      ..setUint16(22, 1, Endian.little) // Mono
      ..setUint32(24, sampleRate, Endian.little)
      ..setUint32(28, sampleRate * 2, Endian.little)
      ..setUint16(32, 2, Endian.little)
      ..setUint16(34, 16, Endian.little)
      ..setUint32(36, 0x64617461) // "data"
      ..setUint32(40, dataLength, Endian.little);
    final output = await file.open(mode: FileMode.write);
    try {
      await output.writeFrom(header.buffer.asUint8List());
      // The rest reads as zeros.
      await output.truncate(44 + dataLength);
    } finally {
      await output.close();
    }
  }

  Player _ensurePlayer() {
    final existing = _player;
    if (existing != null) return existing;
    _ensureInitialized();
    // The picture is drawn as a bare texture, so mpv (libass) must draw the
    // subtitles into it; the default leaves them to a widget this app lacks.
    final player = Player(
      configuration: const PlayerConfiguration(libass: true),
    );
    final controller = VideoController(player);
    _player = player;
    _controller = controller;
    controller.id.addListener(_textureChanged);
    _textureChanged();
    _subscriptions.addAll([
      player.stream.width.listen((_) => _sizeChanged()),
      player.stream.height.listen((_) => _sizeChanged()),
      player.stream.tracks.listen((tracks) {
        _preferDecodableAudio(player, tracks);
        _audio = [
          for (final track in tracks.audio)
            if (track.id != "auto" && track.id != "no")
              TrackOption(
                id: track.id,
                title: track.title,
                language: track.language,
              ),
        ];
        bool real(String id) => id != "auto" && id != "no";
        _subtitles = [
          for (final track in tracks.subtitle)
            if (real(track.id))
              TrackOption(
                id: track.id,
                title: track.title,
                language: track.language,
                // The bundled libmpv has no decoder for Blu-ray (PGS)
                // subtitles, so such a track would show nothing.
                supported: track.codec != "hdmv_pgs_subtitle",
              ),
        ];
        notifyListeners();
      }),
      if (Platform.isAndroid)
        player.stream.subtitle.listen(
          (lines) => _drawing.line(lines.first),
        ),
      player.stream.track.listen((track) {
        final audio = track.audio.id;
        _audioId = audio == "auto" || audio == "no" ? null : audio;
        final id = track.subtitle.id;
        _subtitleId = id == "auto" || id == "no" ? null : id;
        notifyListeners();
      }),
    ]);
    return player;
  }

  void _textureChanged() => textureId.value = _controller?.id.value;

  void _sizeChanged() {
    final state = _player?.state;
    final width = state?.width ?? 0;
    final height = state?.height ?? 0;
    final size = _active && width > 0 && height > 0
        ? Size(width.toDouble(), height.toDouble())
        : null;
    if (size == _size) return;
    _size = size;
    notifyListeners();
  }

  /// How long a file may take to tell its length before it is taken as
  /// unreadable.
  static const Duration _openTimeout = Duration(seconds: 20);

  final List<StreamSubscription<Object?>> _playback = [];

  /// How long a file's first picture is waited for.
  static const Duration _pictureTimeout = Duration(seconds: 3);

  Future<void> _endPlayback() async {
    for (final subscription in _playback) {
      unawaited(subscription.cancel());
    }
    _playback.clear();
  }

  late final SubtitleDrawing _drawing = SubtitleDrawing(
    setLibassVisible: (visible) {
      final native = _player?.platform;
      if (native is NativePlayer) {
        unawaited(
          native.setProperty("sub-visibility", visible ? "yes" : "no"),
        );
      }
    },
  );

  @override
  ValueListenable<String> get drawnSubtitle => _drawing.drawn;

  /// The wait of the latest [play], which a [stop] ends.
  PictureWait? _picture;

  /// mpv's address for [location].
  String _address(String location) {
    final address = playableAddress(location, movedFiles);
    // media_kit remembers that a content address could not be opened, and
    // never tries it again unless that is forgotten.
    if (Platform.isAndroid &&
        address.startsWith("content:") &&
        AndroidContentUriProvider.openFileDescriptorSync(address) <= 0) {
      AndroidContentUriProvider.closeFileDescriptorSync(address);
    }
    return address;
  }

  /// Where files picked on an iPhone are now, by the path they were picked
  /// at.
  Map<String, String> movedFiles = const {};

  /// The decoding mpv was set to, while a file plays in software instead.
  String? _hardwareDecoding;

  Future<void> _reopenInSoftware(
    Player player,
    String location,
    int request,
    DecoderFallback fallback,
  ) async {
    Arcane.log(
      "Playing the video with software decoding",
      level: Level.info,
      module: "VideoEngine",
      metadata: {"location": location},
    );
    try {
      final native = player.platform;
      if (native is! NativePlayer) return;
      final hardware = await native.getProperty("hwdec");
      if (request != _request) return;
      _hardwareDecoding ??= hardware;
      await native.setProperty("hwdec", "no");
      if (request != _request) return;
      await player.open(Media(_address(location)));
    } on Object catch (error) {
      Arcane.log(
        "Could not play the video",
        level: Level.warning,
        module: "VideoEngine",
        metadata: {"location": location, "error": "$error"},
      );
    } finally {
      fallback.reopened();
    }
  }

  @override
  Future<Duration?> play(
    String location, {
    required double volume,
    required double speed,
    required VoidCallback onFinished,
  }) async {
    _fellBack = false;
    final request = ++_request;
    await _endPlayback();
    final player = _ensurePlayer();
    final length = Completer<Duration?>();
    // Only an Android decoder is known to fail after the file has loaded.
    final fallback = DecoderFallback(canRetry: Platform.isAndroid);
    _picture?.cancel();
    final picture = _picture = PictureWait();
    _playback.addAll([
      player.stream.duration.listen((value) {
        if (value > Duration.zero && !length.isCompleted) {
          length.complete(value);
        }
      }),
      player.stream.error.listen((error) {
        // A sound format the build cannot decode (TrueHD) leaves the picture
        // to play; only the file itself failing is a failure to play.
        if (_audioDecoderFailure.hasMatch(error)) {
          Arcane.log(
            "Playing the video without sound",
            level: Level.info,
            module: "VideoEngine",
            metadata: {"location": location, "error": error},
          );
          return;
        }
        switch (fallback.answer(error)) {
          case DecoderAnswer.retry:
            unawaited(_reopenInSoftware(player, location, request, fallback));
            return;
          case DecoderAnswer.ignore:
            return;
          case DecoderAnswer.fail:
            break;
        }
        Arcane.log(
          "Could not play the video",
          level: Level.warning,
          module: "VideoEngine",
          metadata: {"location": location, "error": error},
        );
        if (!length.isCompleted) length.complete(null);
      }),
      player.stream.width.listen(picture.width),
      player.stream.tracks.listen((tracks) {
        bool real(String id) => id != "auto" && id != "no";
        picture.tracks(
          video: tracks.video.where((t) => real(t.id)).length,
          audio: tracks.audio.where((t) => real(t.id)).length,
        );
      }),
      player.stream.completed.listen((completed) {
        if (completed && request == _request && _active) onFinished();
      }),
    ]);
    _seekTarget = null;
    Duration? total;
    try {
      final native = player.platform;
      if (native is NativePlayer) {
        // The cover picture inside an audiobook is no video to play (and
        // its decoder may not be built in).
        await native.setProperty("audio-display", "no");
        await native.setProperty("aid", "auto");
        // The subtitle files beside the video are added by the player
        // (they may be on a share), not found by mpv for local files only.
        await native.setProperty("sub-auto", "no");
        _drawing.stop();
        final decoding = _hardwareDecoding;
        if (decoding != null) {
          _hardwareDecoding = null;
          // Unloaded first: with that file still loaded, mpv would try the
          // decoder on it again and report its failure as the next file's.
          await player.stop();
          await native.setProperty("hwdec", decoding);
        }
        if (Platform.isAndroid) {
          // Without the font the video still plays.
          try {
            final font = await subtitleFontProperties(
              await _folder(),
              File("/system/fonts/Roboto-Regular.ttf"),
            );
            for (final property in font.entries) {
              await native.setProperty(property.key, property.value);
            }
          } on Object catch (error) {
            Arcane.log(
              "Could not set up the subtitle font",
              level: Level.warning,
              module: "VideoEngine",
              metadata: {"error": "$error"},
            );
          }
        }
      }
      await player.setVolume(volume * 100);
      await player.setRate(speed);
      // Stopped or superseded meanwhile: opening would sound it anyway.
      if (request != _request) return null;
      await player.open(Media(_address(location)));
      total = await length.future.timeout(
        _openTimeout,
        onTimeout: () => Duration.zero,
      );
      // An Android decoder can fail after the length is known, and the file
      // is then opened again from the start: the caller's seek and subtitle
      // files wait for that.
      if (Platform.isAndroid && total != null) {
        await picture.done.timeout(_pictureTimeout, onTimeout: () {});
      }
    } on Object catch (error) {
      Arcane.log(
        "Could not play the video",
        level: Level.warning,
        module: "VideoEngine",
        metadata: {"location": location, "error": "$error"},
      );
      total = null;
    }
    if (request != _request) return null;
    if (total == null) {
      await _endPlayback();
      return null;
    }
    _active = true;
    _chapters = const [];
    _sizeChanged();
    notifyListeners();
    unawaited(_loadChapters(player, request));
    return total;
  }

  Duration? _seekTarget;

  /// Since the last seek: the position reads as the target until the
  /// player has got there, so the display does not jump back.
  final Stopwatch _lastSeek = Stopwatch()..start();

  static const Duration _seekSettle = Duration(milliseconds: 500);

  @override
  Duration get position {
    final player = _player;
    if (player == null || !_active) return Duration.zero;
    final target = _seekTarget;
    if (target != null) {
      if (_lastSeek.elapsed < _seekSettle) return target;
      _seekTarget = null;
    }
    return player.state.position;
  }

  @override
  void setPaused(bool paused) {
    final player = _player;
    if (player == null || !_active) return;
    unawaited(paused ? player.pause() : player.play());
  }

  @override
  void seek(Duration position) {
    final player = _player;
    if (player == null || !_active) return;
    _seekTarget = position;
    _lastSeek.reset();
    unawaited(player.seek(position));
  }

  @override
  void setVolume(double volume) {
    final player = _player;
    if (player == null) return;
    unawaited(player.setVolume(volume * 100));
  }

  @override
  void setSpeed(double speed) {
    final player = _player;
    if (player == null) return;
    unawaited(player.setRate(speed));
  }

  /// An error saying an audio format cannot be decoded.
  static final RegExp _audioDecoderFailure = RegExp(
    r"decoder for codec '(truehd|mlp|dts|dts-hd|eac3|ac3|aac|opus|flac|vorbis|mp3|pcm\w*)'",
    caseSensitive: false,
  );

  /// Whether another audio track was chosen for the loaded file.
  bool _fellBack = false;

  /// The build cannot decode TrueHD: plays the file's other sound track
  /// (a Blu-ray rip carries a Dolby Digital one beside it).
  void _preferDecodableAudio(Player player, Tracks tracks) {
    if (_fellBack) return;
    bool lossless(AudioTrack t) =>
        const {"truehd", "mlp"}.contains(t.codec?.toLowerCase());
    final real = [
      for (final t in tracks.audio)
        if (t.id != "auto" && t.id != "no") t,
    ];
    final playing = player.state.track.audio;
    if (!real.any((t) => lossless(t) && (t.id == playing.id))) {
      // Not on TrueHD now (or not yet chosen).
      if (playing.id != "auto") return;
    }
    for (final t in real) {
      if (!lossless(t)) {
        _fellBack = true;
        unawaited(player.setAudioTrack(t));
        return;
      }
    }
  }

  @override
  Future<void> addSubtitleFiles(List<SubtitleFile> files) async {
    final native = _player?.platform;
    if (native is! NativePlayer || !_active) return;
    for (final file in files) {
      try {
        await native.command([
          "sub-add",
          file.location,
          "auto",
          file.title,
          if (file.language != null) file.language!,
        ]);
      } on Object catch (error) {
        Arcane.log(
          "Could not add the subtitle file",
          metadata: {"title": file.title, "error": "$error"},
          level: Level.warning,
          module: "VideoEngine",
        );
      }
    }
  }

  List<TrackOption> _audio = const [];
  String? _audioId;

  List<VideoChapter> _chapters = const [];

  @override
  List<VideoChapter> get chapters => _active ? _chapters : const [];

  Future<void> _loadChapters(Player player, int request) async {
    try {
      final native = player.platform;
      if (native is! NativePlayer) return;
      final json = await native.getProperty("chapter-list");
      if (request != _request) return;
      _chapters = VideoChapter.parse(json);
      notifyListeners();
    } on Object catch (error) {
      Arcane.log(
        "Could not read the chapters",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "VideoEngine",
      );
    }
  }

  @override
  List<TrackOption> get audioTracks => _active ? _audio : const [];

  @override
  String? get audioId => _active ? _audioId : null;

  @override
  void selectAudio(String id) {
    final player = _player;
    if (player == null || !_active) return;
    for (final option in _audio) {
      if (option.id != id) continue;
      // The choice stands against the fallback from TrueHD.
      _fellBack = true;
      _audioId = id;
      notifyListeners();
      unawaited(
        player.setAudioTrack(AudioTrack(id, option.title, option.language)),
      );
      return;
    }
  }

  List<TrackOption> _subtitles = const [];
  String? _subtitleId;

  @override
  List<TrackOption> get subtitles => _active ? _subtitles : const [];

  @override
  String? get subtitleId => _active ? _subtitleId : null;

  @override
  void selectSubtitle(String? id) {
    final player = _player;
    if (player == null || !_active) return;
    TrackOption? option;
    for (final candidate in _subtitles) {
      if (candidate.id == id) option = candidate;
    }
    final track = option == null
        ? SubtitleTrack.no()
        : SubtitleTrack(option.id, option.title, option.language);
    _subtitleId = option?.id;
    _drawing.stop();
    notifyListeners();
    unawaited(_showSubtitle(player, track));
  }

  /// Picks the track and makes sure mpv draws it: a track chosen after the
  /// file loaded stays hidden when `sub-visibility` was switched off.
  Future<void> _showSubtitle(Player player, SubtitleTrack track) async {
    try {
      await player.setSubtitleTrack(track);
      final native = player.platform;
      if (native is NativePlayer) {
        await native.setProperty("sid", track.id == "no" ? "no" : track.id);
        await native.setProperty(
          "sub-visibility",
          track.id == "no" ? "no" : "yes",
        );
      }
    } on Object catch (error) {
      Arcane.log(
        "Could not select the subtitles",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "VideoEngine",
      );
    }
  }

  @override
  Future<void> stop() async {
    final request = ++_request;
    _picture?.cancel();
    await _abandonExtraction();
    await _endPlayback();
    _seekTarget = null;
    _subtitles = const [];
    _subtitleId = null;
    _drawing.stop();
    _audio = const [];
    _audioId = null;
    _chapters = const [];
    if (_active) {
      _active = false;
      _size = null;
      notifyListeners();
    }
    // Also while a file is still loading, which sounds already.
    if (request == _request) await _player?.stop();
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _controller?.id.removeListener(_textureChanged);
    unawaited(_player?.dispose());
    unawaited(_extractor?.dispose());
    for (final path in _audioFiles.values) {
      _delete(File(path));
    }
    textureId.dispose();
    _drawing.drawn.dispose();
    super.dispose();
  }
}
