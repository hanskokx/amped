import "dart:async";
import "dart:io";

import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:dart_cast/dart_cast.dart";
import "package:flutter/foundation.dart";

/// What the player needs of a cast to a device: while [active], it follows
/// the device's position and hands pause, seek and volume to it.
abstract class VideoCast extends ChangeNotifier {
  /// Whether a video is playing on a device.
  bool get active;

  /// How far the device is into the video.
  Duration get position;

  /// Whether the device has the video paused.
  bool get paused;

  /// Whether a device is being connected to and loaded.
  bool get connecting => false;

  /// The device's volume, 0..1, or null until it has said.
  double? get volume => null;

  /// Whether the video is moving from one device to another.
  bool get switching => false;

  void setPaused(bool paused);

  /// Keeps the cast for the next track, which the player is starting.
  void hold();

  void seek(Duration position);

  /// [volume] is 0..1.
  void setVolume(double volume);

  /// Ends the cast, and stops the device. [position] keeps where it was.
  /// With [silent], nothing follows from it, as when the player moves on to
  /// another video.
  Future<void> stop({bool silent = false});
}

/// Serves the pictures that go with what is cast (a cover, a frame of the
/// video) to the device, which fetches them over the network.
class CastArtworkServer {
  HttpServer? _server;
  final Map<String, (Uint8List, String)> _pictures = {};
  int _next = 0;

  /// Makes [bytes] available to a device at [deviceAddress], and returns
  /// the address it fetches them from, or `null` when this machine has no
  /// address on the device's network.
  Future<String?> serve(
    Uint8List bytes, {
    required String deviceAddress,
  }) async {
    final host = await NetworkUtils.getLocalIpAddress(
      targetDeviceIp: deviceAddress,
    );
    if (host == null) return null;
    final server = _server ??= await _start();
    final token = "${_next++}";
    final png = bytes.length > 4 && bytes[0] == 0x89 && bytes[1] == 0x50;
    _pictures[token] = (bytes, png ? "image/png" : "image/jpeg");
    // Only the latest few: a device has fetched the one it shows.
    while (_pictures.length > 4) {
      _pictures.remove(_pictures.keys.first);
    }
    return "http://$host:${server.port}/$token";
  }

  Future<HttpServer> _start() async {
    final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    unawaited(
      server.forEach((request) async {
        final picture = _pictures[request.uri.pathSegments.firstOrNull];
        final response = request.response;
        if (picture == null) {
          response.statusCode = HttpStatus.notFound;
        } else {
          // A receiver app draws it from its own web page.
          response.headers
            ..set("Access-Control-Allow-Origin", "*")
            ..contentType = ContentType.parse(picture.$2);
          response.contentLength = picture.$1.length;
          if (request.method != "HEAD") response.add(picture.$1);
        }
        try {
          await response.close();
        } on Object {
          // The device went away.
        }
      }),
    );
    return server;
  }

  Future<void> close() async {
    _pictures.clear();
    await _server?.close(force: true);
    _server = null;
  }
}

/// Why a video could not be sent to a device.
enum CastFailure { unsupported, failed }

/// What a cast device is, as far as it says.
enum CastDeviceKind { tv, speaker, group, receiver }

/// A device that plays video from this machine.
@immutable
class CastTarget {
  const CastTarget({
    required this.id,
    required this.name,
    this.protocol = CastProtocol.chromecast,
    this.kind = CastDeviceKind.tv,
  });

  final String id;
  final String name;
  final CastProtocol protocol;
  final CastDeviceKind kind;
}

/// Finds cast devices on the network and plays a video on one, through
/// `dart_cast`. The device fetches the video from a server `dart_cast`
/// starts on this machine's address on the local network.
class VideoCastController extends VideoCast {
  VideoCastController({
    CastService? service,
    this._lookup,
    this.pauseWhenLost = false,
    this.onStarted,
    this.onEnded,
    this.onFinished,
  }) : _given = service {
    CastLogger.setCallback(_logCast);
  }

  final CastService? _given;

  /// How devices are found, or null for `dart_cast`'s own multicast DNS.
  final MdnsLookup? _lookup;

  /// Whether a cast that ends without being asked to comes back paused, as on
  /// a phone, which must not start to sound in a pocket.
  final bool pauseWhenLost;

  /// Where a message of `dart_cast` starts to quote what was sent or received.
  static final RegExp _quotedBody = RegExp(r"\bpayload\b|[\r\n]");

  /// Passes what `dart_cast` reports on to the log, but for its debug messages
  /// and any body it quotes: they hold playlists, subtitles and the title of
  /// what plays.
  static void _logCast(String level, String message) {
    if (level == "DEBUG") return;
    Arcane.log(
      "dart_cast reported",
      level: switch (level) {
        "ERROR" => Level.error,
        "WARNING" => Level.warning,
        "INFO" => Level.info,
        _ => Level.debug,
      },
      module: "dart_cast",
      metadata: {"message": message.split(_quotedBody).first},
    );
  }

  late final CastService _service =
      _given ??
      CastService(
        discoveryProviders: [
          ChromecastDiscoveryProvider(mdnsLookup: _lookup),
          FcastDiscoveryProvider(mdnsLookup: _lookup),
        ],
        sessionFactory: (device) => device.protocol == CastProtocol.fcast
            ? FcastSession(device: device)
            : ChromecastSession(device: device),
      );

  final CastArtworkServer _artwork = CastArtworkServer();

  /// Called with the video's position on the device when the cast ends.
  final void Function(Duration position, bool wasPaused)? onEnded;

  /// Called when the device ends the video by itself, so the player can
  /// move on to the next.
  final VoidCallback? onFinished;

  /// Called when a video starts playing on a device, so the player can stop
  /// playing it here.
  final VoidCallback? onStarted;

  final Map<String, CastDevice> _devices = {};
  StreamSubscription<List<CastDevice>>? _discovery;
  CastSession? _session;
  final List<StreamSubscription<Object?>> _listening = [];

  List<CastTarget> _targets = const [];
  bool _discovering = false;
  bool _active = false;
  bool _paused = false;
  bool _connecting = false;
  bool _holding = false;

  /// Whether the track has gone to a device and not come back.
  bool _away = false;
  double? _volume;

  /// Runs while the device's reports may still be from before a level set
  /// here.
  Timer? _settling;

  /// What the device last said while [_settling].
  double? _reported;

  /// Counts the casts and stops, so that an attempt still waiting for its
  /// device knows it was left behind.
  int _attempt = 0;

  /// Whether the player wants what is being loaded paused.
  bool _pauseAsked = false;

  /// Whether the device has played since the last load.
  bool _playedSinceLoad = false;
  Duration _position = Duration.zero;
  CastTarget? _current;
  CastFailure? _failure;

  /// The cast devices found so far.
  List<CastTarget> get targets => _targets;

  bool get discovering => _discovering;

  /// Whether the cast waits for the next track.
  bool get holding => _holding;

  @override
  bool get connecting => _connecting;

  /// The device playing, or being connected to.
  CastTarget? get current => _current;

  /// Why the last attempt to cast failed; cleared by the next.
  CastFailure? get failure => _failure;

  @override
  bool get active => _active;

  @override
  double? get volume => _volume;

  @override
  bool get switching => _connecting && _away;

  @override
  Duration get position => _position;

  @override
  bool get paused => _paused;

  /// Formats a Chromecast can't play as they are: it takes the containers
  /// and the sound named in [mediaType], and nothing else.
  static const Set<String> _chromecastUnplayable = {
    "mkv",
    "avi",
    "wmv",
    "wma",
    "flv",
    "ts",
    "m2ts",
    "mpg",
    "mpeg",
    "ape",
    "pls",
    "m3u",
    "asx",
    "xspf",
  };

  /// Formats an FCast receiver can't play as they are. A receiver plays
  /// what a [CastMediaType] describes, Matroska and transport stream
  /// included; a format no [CastMediaType] describes is never sent, as the
  /// device would be told a type the file does not have.
  static const Set<String> _fcastUnplayable = {
    "avi",
    "wmv",
    "wma",
    "flv",
    "mpg",
    "mpeg",
    "ape",
    "pls",
    "m3u",
    "asx",
    "xspf",
  };

  /// How [location] goes to a device speaking [protocol], or `null` when
  /// the device can't play it as it is: an MP4, M4V, MOV, WebM, MP3, M4A,
  /// AAC, FLAC, WAV, Ogg or Opus file on this machine, or an address of
  /// one, an HLS address, or an address with no extension (a radio station,
  /// an item on a server), which is tried. An FCast receiver takes
  /// Matroska and transport stream as well, which a Chromecast cannot.
  static CastMediaType? mediaType(
    String location, {
    CastProtocol protocol = CastProtocol.chromecast,
  }) {
    // A file picked on Android, which only this phone can read.
    if (location.startsWith("content://")) return null;
    final isUrl = RegExp(
      r"^https?://",
      caseSensitive: false,
    ).hasMatch(location);
    final path = isUrl ? Uri.tryParse(location)?.path ?? "" : location;
    final dot = path.lastIndexOf(".");
    final slash = path.lastIndexOf(RegExp(r"[/\\]"));
    final extension = dot > slash ? path.substring(dot + 1).toLowerCase() : "";
    if (extension == "m3u8") return isUrl ? CastMediaType.hls : null;
    if (extension.isEmpty) return isUrl ? CastMediaType.mp4 : null;
    final unplayable = protocol == CastProtocol.fcast
        ? _fcastUnplayable
        : _chromecastUnplayable;
    if (unplayable.contains(extension)) return null;
    if (protocol == CastProtocol.fcast) {
      if (extension == "mkv") return CastMediaType.mkv;
      if (extension == "ts" || extension == "m2ts") {
        return CastMediaType.mpegTs;
      }
    }
    if (isUrl) return CastMediaType.mp4;
    return const {
          "mp4",
          "m4v",
          "mov",
          "webm",
          "mp3",
          "m4a",
          "m4b",
          "aac",
          "flac",
          "wav",
          "ogg",
          "oga",
          "opus",
        }.contains(extension)
        ? CastMediaType.mp4
        : null;
  }

  static const Map<String, String> _audioTypes = {
    "mp3": "audio/mpeg",
    "m4a": "audio/mp4",
    "m4b": "audio/mp4",
    "aac": "audio/aac",
    "flac": "audio/flac",
    "wav": "audio/wav",
    "ogg": "audio/ogg",
    "oga": "audio/ogg",
    "opus": "audio/ogg",
  };

  /// The MIME type to tell a device [location] has when it is sound, or
  /// `null` for anything else. Sound told to be `video/mp4` makes a Chromecast
  /// show its video layout, with no cover. An address with no extension
  /// (a station) is asked what it is.
  static Future<String?> audioType(String location) async {
    final isUrl = RegExp(
      r"^https?://",
      caseSensitive: false,
    ).hasMatch(location);
    final path = isUrl ? Uri.tryParse(location)?.path ?? "" : location;
    final dot = path.lastIndexOf(".");
    final slash = path.lastIndexOf(RegExp(r"[/\\]"));
    final extension = dot > slash ? path.substring(dot + 1).toLowerCase() : "";
    if (_audioTypes.containsKey(extension)) return _audioTypes[extension];
    if (!isUrl || extension.isNotEmpty) return null;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final request = await client
          .getUrl(Uri.parse(location))
          .timeout(const Duration(seconds: 4));
      final response = await request.close().timeout(
        const Duration(seconds: 4),
      );
      final type = response.headers.contentType?.mimeType;
      // Only the headers are wanted; a station never ends.
      unawaited(response.drain<void>().catchError((Object _) {}));
      return type != null && type.startsWith("audio/") ? type : null;
    } on Object {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// The protocols the devices found here speak, as [canCast] asks before
  /// a device is chosen. It mirrors the providers [VideoCastController]
  /// wires into its default [CastService].
  static const List<CastProtocol> _deviceProtocols = [
    CastProtocol.chromecast,
    CastProtocol.fcast,
  ];

  /// Whether [location] may go to a device: [mediaType] takes it for some
  /// protocol a device here speaks, or it is a track of a media server. An
  /// item of a network share is not: a device cannot sign in to one.
  /// The device chosen has to play it as well; [cast] reports it when the
  /// one chosen cannot.
  static bool canCast(String location) =>
      !SourceLocation.isShare(location) &&
      (SourceLocation.isSource(location) ||
          _deviceProtocols.any(
            (protocol) => mediaType(location, protocol: protocol) != null,
          ));

  /// What [device] is. A Chromecast says so in its discovery record: `md`
  /// is its model and `ca` what it can do (1 is a screen, 32 a group). An
  /// FCast receiver says nothing of it.
  static CastDeviceKind kindOf(CastDevice device) {
    if (device.protocol == CastProtocol.fcast) return CastDeviceKind.receiver;
    final abilities = int.tryParse(device.metadata["ca"] ?? "");
    if (device.metadata["md"] == "Google Cast Group" ||
        (abilities ?? 0) & 32 != 0) {
      return CastDeviceKind.group;
    }
    return abilities != null && abilities & 1 == 0
        ? CastDeviceKind.speaker
        : CastDeviceKind.tv;
  }

  /// Looks for cast devices for a few seconds.
  void discover() {
    if (_discovering) return;
    _discovering = true;
    notifyListeners();
    _discovery?.cancel();
    _discovery = _service
        .startDiscovery(timeout: const Duration(seconds: 6))
        .listen(
          (found) {
            for (final device in found) {
              _devices[device.id] = device;
            }
            _targets = [
              for (final device in _devices.values)
                CastTarget(
                  id: device.id,
                  name: device.name,
                  protocol: device.protocol,
                  kind: kindOf(device),
                ),
            ];
            notifyListeners();
          },
          onError: (Object error) => _discoveryEnded(error),
          onDone: _discoveryEnded,
        );
  }

  void _discoveryEnded([Object? error]) {
    if (error != null) {
      Arcane.log(
        "Looking for devices failed",
        level: Level.warning,
        module: "VideoCastController",
        metadata: {"error": "$error"},
      );
    }
    _discovering = false;
    notifyListeners();
  }

  /// Shows that the address of what plays could not be found.
  void failed() {
    _failure = CastFailure.failed;
    notifyListeners();
  }

  /// Plays [location] on [target], starting [from] into it.
  Future<void> cast(
    CastTarget target,
    String location, {
    required String title,
    required Duration from,
    required bool paused,
    Uint8List? picture,
  }) async {
    final device = _devices[target.id];
    if (device == null) {
      Arcane.log(
        "The device is no longer known",
        level: Level.warning,
        module: "VideoCastController",
        metadata: {"device": target.name},
      );
      _refuse();
      return;
    }
    // What a device plays depends on the protocol it speaks.
    final type = mediaType(location, protocol: device.protocol);
    if (type == null) {
      Arcane.log(
        "The device cannot play that format",
        level: Level.warning,
        module: "VideoCastController",
        metadata: {
          "device": target.name,
          "protocol": device.protocol.name,
          "location": location,
        },
      );
      _refuse();
      return;
    }
    // Moving on to the next track keeps the connection to the device.
    final following = _active && _session != null && _current?.id == target.id;
    // The player has moved on to this track, and waits for the device.
    final handover = _holding;
    final attempt = ++_attempt;
    // Let go of after the new cast is said to be on, so that nothing sounds
    // here while the old device answers.
    final left = following ? null : _reset();
    _holding = handover;
    _pauseAsked = paused;
    _failure = null;
    _connecting = true;
    _playedSinceLoad = false;
    _current = target;
    _position = from;
    notifyListeners();
    try {
      await _close(left);
      if (attempt != _attempt) return;
      final session = following ? _session! : await _service.connect(device);
      if (attempt != _attempt) {
        if (!following) {
          await _guard(session.disconnect);
          session.dispose();
        }
        return;
      }
      if (!following) {
        _session = session;
        _volume = session.volume;
        _listening
          ..add(
            session.positionStream.listen((at) {
              // Still the track the player has moved on from.
              if (_holding) return;
              _position = at;
              notifyListeners();
            }),
          )
          ..add(session.stateStream.listen(_stateChanged))
          ..add(session.volumeStream.listen(_volumeReported));
      }
      String? imageUrl;
      if (picture != null) {
        imageUrl = await _artwork.serve(
          picture,
          deviceAddress: device.address.address,
        );
      }
      final contentType = await audioType(location);
      final isUrl = location.contains("://");
      if (attempt != _attempt) return;
      await session.loadMedia(
        isUrl
            ? CastMedia(
                url: location,
                type: type,
                title: title,
                imageUrl: imageUrl,
                contentType: contentType,
                startPosition: from,
              )
            : CastMedia.file(
                filePath: location,
                type: type,
                title: title,
                imageUrl: imageUrl,
                contentType: contentType,
                startPosition: from,
              ),
      );
      if (attempt != _attempt) return;
      if (_pauseAsked) await session.pause();
      if (attempt != _attempt) return;
      _active = true;
      _holding = false;
      _paused = _pauseAsked;
      _connecting = false;
      _away = true;
      onStarted?.call();
      notifyListeners();
    } on Object catch (error) {
      // Stopped or replaced meanwhile: its failing says nothing.
      if (attempt != _attempt) return;
      Arcane.log(
        "Could not cast the video",
        level: Level.warning,
        module: "VideoCastController",
        metadata: {"device": target.name, "error": "$error"},
      );
      final away = _away;
      _away = false;
      final paused = _pauseAsked || pauseWhenLost;
      final failed = _reset();
      _failure = CastFailure.failed;
      notifyListeners();
      await _close(failed);
      // A track that was to follow, or was on another device, is played
      // here instead.
      if (following || handover || away) onEnded?.call(from, paused);
    }
  }

  /// The device chosen cannot take what was to be cast. A track that was to
  /// follow ends the cast.
  void _refuse() {
    _failure = CastFailure.unsupported;
    notifyListeners();
    if (_holding) unawaited(drop());
  }

  void _stateChanged(SessionState state) {
    switch (state) {
      case SessionState.playing:
        _playedSinceLoad = true;
        _paused = false;
      case SessionState.paused:
        _paused = true;
      case SessionState.disconnected:
        if (_active) unawaited(drop());
        return;
      case SessionState.idle:
        if (!_active || _connecting || _holding) return;
        final length = _session?.duration ?? Duration.zero;
        final ended =
            _playedSinceLoad &&
            (length <= Duration.zero ||
                _position >= length - const Duration(seconds: 5));
        if (ended) {
          // The video reached its end on the device: the player moves on,
          // and sends the next one here.
          onFinished?.call();
        } else {
          // The device dropped it: it never played, or it was stopped on
          // the device. It plays here.
          Arcane.log(
            "The device stopped the video",
            level: Level.warning,
            module: "VideoCastController",
            metadata: {
              "playedSinceLoad": _playedSinceLoad,
              "positionMs": _position.inMilliseconds,
              "lengthMs": length.inMilliseconds,
            },
          );
          if (!_playedSinceLoad) _failure = CastFailure.failed;
          unawaited(drop());
        }
        return;
      default:
        return;
    }
    notifyListeners();
  }

  @override
  void setPaused(bool paused) {
    _paused = paused;
    _pauseAsked = paused;
    final session = _session;
    if (session != null) {
      unawaited(_guard(() => paused ? session.pause() : session.play()));
    }
    notifyListeners();
  }

  @override
  void hold() {
    if (!_active && !_connecting) return;
    _holding = true;
    _position = Duration.zero;
    notifyListeners();
  }

  @override
  void seek(Duration position) {
    _position = position;
    final session = _session;
    // Held, the position is where the next track is to start.
    if (session != null && !_holding) {
      unawaited(_guard(() => session.seek(position)));
    }
    notifyListeners();
  }

  @override
  void setVolume(double volume) {
    final session = _session;
    if (!_active || session == null) return;
    final level = volume.clamp(0.0, 1.0);
    _volume = level;
    _settling?.cancel();
    _reported = null;
    _settling = Timer(const Duration(milliseconds: 500), () {
      // The device's answer may have come before this, and not come again.
      final level = _reported;
      if (level != null) _volumeReported(level);
    });
    unawaited(_guard(() => session.setVolume(level)));
    notifyListeners();
  }

  void _volumeReported(double level) {
    if (_settling?.isActive ?? false) {
      _reported = level;
      return;
    }
    _reported = null;
    _volume = level;
    notifyListeners();
  }

  Future<void> _guard(Future<void> Function() call) async {
    try {
      await call();
    } on Object catch (error) {
      Arcane.log(
        "A cast device did not take a command",
        level: Level.warning,
        module: "VideoCastController",
        metadata: {"error": "$error"},
      );
    }
  }

  @override
  Future<void> stop({bool silent = false}) => _stop(silent: silent);

  /// Ends a cast nobody asked to stop: the device went away or dropped what
  /// it played, or the next track cannot go to it.
  Future<void> drop() => _stop(lost: true);

  Future<void> _stop({bool silent = false, bool lost = false}) async {
    _attempt++;
    if (!_active && !_connecting && _session == null) {
      _away = false;
      return;
    }
    // The player waits for the device with a track it has moved on to.
    final handedOver = _holding;
    final at = _position;
    final wasPaused = _paused || (lost && pauseWhenLost);
    final wasActive = _active;
    final away = _away;
    _away = false;
    await _end(notify: true);
    if ((wasActive || handedOver || away) && !silent) {
      onEnded?.call(at, wasPaused);
    }
  }

  Future<void> _end({required bool notify}) async {
    final session = _reset();
    // Told now: the device may take seconds to answer.
    if (notify) notifyListeners();
    await _close(session);
  }

  /// Forgets the cast at once, and returns its session, which is still to be
  /// closed.
  CastSession? _reset() {
    _active = false;
    _connecting = false;
    _holding = false;
    _current = null;
    _volume = null;
    _settling?.cancel();
    for (final subscription in _listening) {
      unawaited(subscription.cancel());
    }
    _listening.clear();
    final session = _session;
    _session = null;
    return session;
  }

  Future<void> _close(CastSession? session) async {
    if (session == null) return;
    await _guard(session.stop);
    await _guard(session.disconnect);
    session.dispose();
  }

  @override
  void dispose() {
    _attempt++;
    unawaited(_discovery?.cancel());
    unawaited(_end(notify: false));
    unawaited(_service.dispose());
    unawaited(_artwork.close());
    super.dispose();
  }
}
