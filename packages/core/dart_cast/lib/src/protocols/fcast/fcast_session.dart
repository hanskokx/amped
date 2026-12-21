/// FcastSession — full lifecycle management for FCast v4 casting.
///
/// Extends [CastSession] to manage the version-negotiation + TLS upgrade,
/// the keep-alive, the media proxy, and playback state synchronisation
/// against an FUTO FCast receiver. Unlike Chromecast, the receiver
/// auto-plays after a Load and pushes its playback state back, so the
/// session state machine is driven by receiver pushes.
library;

import "dart:async";
import "dart:typed_data";

import "../../core/cast_device.dart";
import "../../core/cast_exceptions.dart";
import "../../core/cast_media.dart";
import "../../core/cast_session.dart";
import "../../core/media_proxy.dart";
import "../../utils/logger.dart";
import "fcast_codec.dart";
import "fcast_framing.dart";
import "fcast_schema.dart";
import "fcast_transport.dart";

/// How long [FcastSession.loadMedia] waits for the receiver to report a
/// playable state after sending the Load command.
const Duration _loadTimeout = Duration(seconds: 15);

/// The progress-push interval requested from the receiver right after a
/// Load. The receiver sanitizes anything below 100ms.
const Duration _progressUpdateInterval = Duration(milliseconds: 500);

/// Ticks without an inbound packet before the session pings the receiver,
/// mirroring the reference implementation's `TICKS_BEFORE_PING`. The
/// session is dropped after twice this many ticks with a ping unanswered.
const int _ticksBeforePing = 3;

/// A cast session against an FCast (FUTO) receiver.
class FcastSession extends CastSession {
  final FcastTransport _transport;
  final MediaProxy _proxy;

  StreamSubscription<FcastPacket>? _packetSubscription;
  Timer? _keepaliveTimer;

  /// Ticks since the last inbound packet; drives the ping/pong keep-alive.
  int _ticksSincePacket = 0;

  /// Whether a ping is outstanding. ANY inbound packet clears it, exactly
  /// as the reference session does.
  bool _waitingForPong = false;

  /// Guard to prevent concurrent [loadMedia] calls from sending multiple
  /// Load commands.
  bool _isLoadingMedia = false;

  /// Completes when the receiver reports a playable state for the
  /// in-flight load, or fails when it reports an Error or the connection
  /// drops. Null when no load is in flight.
  Completer<void>? _loadCompleter;

  /// Whether a load has completed successfully. Playback commands require
  /// a loaded item.
  bool _hasLoadedMedia = false;

  /// Subtitle upstream URLs keyed by the label sent in AddSubtitleSource.
  /// The receiver publishes that exact name as the track title in its
  /// TracksAvailable push, and that title maps track ids back to URLs.
  final Map<String, String> _subtitleUrlsByLabel = <String, String>{};

  /// Receiver-assigned track ids keyed by the subtitle's upstream URL,
  /// learned from TracksAvailable. `setSubtitle` looks up the active
  /// subtitle here to send the correct ChangeTrack id.
  final Map<String, int> _subtitleTrackIds = <String, int>{};

  /// Creates an [FcastSession] for the given [device].
  ///
  /// An optional [transport] replaces the real TCP + TLS transport; tests
  /// use it (or [FcastSession.withMocks]) to run without a receiver.
  FcastSession({required CastDevice device, FcastTransport? transport})
    : _transport = transport ?? RealFcastTransport(),
      _proxy = MediaProxy(),
      super(device);

  /// Creates an [FcastSession] with a fake [transport] for testing.
  ///
  /// [proxy] is an optional [MediaProxy] instance; a real [MediaProxy] is
  /// created if not provided.
  FcastSession.withMocks({
    required CastDevice device,
    required FcastTransport transport,
    MediaProxy? proxy,
  }) : _transport = transport,
       _proxy = proxy ?? MediaProxy(),
       super(device);

  // ---------------------------------------------------------------------------
  // Connect lifecycle
  // ---------------------------------------------------------------------------

  /// Connects to the FCast device.
  ///
  /// Sequence: TCP connect -> Version{4} exchange -> TLS 1.3 upgrade with
  /// SPKI pinning -> SenderIntroduction + CompanionHelloRequest -> start
  /// the keep-alive. The receiver pushes its ReceiverIntroduction and a
  /// volume seed right after the upgrade; those arrive on the packet
  /// stream like any other message.
  @override
  Future<void> connect() async {
    CastLogger.info(
      "FCast: connecting to ${device.name} at "
      "${device.address.address}:${device.port}",
    );
    stateMachine.transitionTo(SessionState.connecting);
    try {
      await _transport.connect(device);
      _packetSubscription = _transport.packets.listen(
        _handlePacket,
        onError: (Object error) {
          CastLogger.warning("FCast: packet stream error: $error");
          _onSocketLost();
        },
        onDone: _onSocketLost,
      );
      _sendFlatbuf(
        const FcastSenderIntroductionMessage(
          FcastDeviceInfo(displayName: "Amped", appName: "Amped"),
        ),
      );
      // Tells the receiver this sender supports companion resources. This
      // implementation does not use them, but sending the hello matches
      // the reference sender and costs one empty table.
      _sendFlatbuf(const FcastCompanionHelloRequestMessage());
      _startKeepalive();
      stateMachine.transitionTo(SessionState.connected);
    } catch (e) {
      CastLogger.error("FCast: connect failed: $e");
      stateMachine.transitionTo(SessionState.disconnected);
      await _transport.close();
      rethrow;
    }
  }

  // ---------------------------------------------------------------------------
  // Media loading
  // ---------------------------------------------------------------------------

  @override
  Future<void> loadMedia(CastMedia media) async {
    if (stateMachine.state == SessionState.disconnected) {
      throw StateError("Not connected. Call connect() first.");
    }

    if (_isLoadingMedia) {
      CastLogger.warning(
        "FCast: loadMedia called while already loading — ignoring",
      );
      return;
    }
    _isLoadingMedia = true;

    try {
      await _loadMediaInternal(media);
    } finally {
      _isLoadingMedia = false;
    }
  }

  Future<void> _loadMediaInternal(CastMedia media) async {
    stateMachine.transitionTo(SessionState.loading);

    await _proxy.start(targetDeviceIp: device.address.address);

    final proxyUrl = _registerMedia(media);

    // The token is consistently the second path segment regardless of
    // route shape (/stream/<token>, /file/<token>.ext, …), so keeping it
    // across cleanup protects the media being cast right now.
    final urlSegments = Uri.parse(proxyUrl).pathSegments;
    final newToken =
        urlSegments.length >= 2 ? urlSegments[1] : urlSegments.last;
    _proxy.cleanupPreviousMedia(excludeToken: newToken);

    // Register subtitles and remember which label maps to which upstream
    // URL: the receiver publishes the exact name we send in its
    // TracksAvailable push, and that title is how track ids map back.
    _subtitleUrlsByLabel.clear();
    _subtitleTrackIds.clear();
    final subtitleProxyUrls = <String, String>{};
    for (final sub in media.subtitles) {
      final proxySubUrl = _proxy.registerSubtitle(sub.url);
      subtitleProxyUrls[sub.url] = proxySubUrl;
      _subtitleUrlsByLabel[sub.label] = sub.url;
    }

    final item = FcastMediaItem(
      container: media.contentType ?? _contentTypeForMedia(media.type),
      sourceUrl: proxyUrl,
      startTime: media.startPosition,
      title: media.title,
      thumbnailUrl: media.imageUrl,
    );

    CastLogger.info(
      "FCast: LOAD container=${item.container} url=$proxyUrl "
      "subtitles=${media.subtitles.length} "
      "startPosition=${media.startPosition?.inMilliseconds ?? 0}ms",
    );

    // The receiver auto-plays after Load and drives the session state from
    // its own pushes; wait for the first playable state before returning.
    final completer = Completer<void>();
    _loadCompleter = completer;
    try {
      _sendFlatbuf(FcastLoadMessage(item));
      // Queue the progress-push request right behind the Load, as the
      // reference sender does.
      _sendFlatbuf(
        const FcastSetProgressUpdateIntervalMessage(_progressUpdateInterval),
      );
      for (final sub in media.subtitles) {
        _sendFlatbuf(
          FcastAddSubtitleSourceMessage(
            url: subtitleProxyUrls[sub.url]!,
            select: sub.url == media.defaultSubtitle?.url,
            name: sub.label,
          ),
        );
      }
      await completer.future.timeout(
        _loadTimeout,
        onTimeout: () {
          throw MediaLoadFailedException(
            "FCast loadMedia timed out after ${_loadTimeout.inSeconds} "
            "seconds — receiver never reported a playable state",
          );
        },
      );
      _hasLoadedMedia = true;
      CastLogger.info("FCast: LOAD acknowledged — receiver is playing");
    } catch (e) {
      _hasLoadedMedia = false;
      if (stateMachine.canTransitionTo(SessionState.idle)) {
        stateMachine.transitionTo(SessionState.idle);
      }
      rethrow;
    } finally {
      _loadCompleter = null;
    }
  }

  /// Registers [media] with the proxy and returns the URL to hand to the
  /// receiver.
  String _registerMedia(CastMedia media) {
    if (media.source != null) {
      return _proxy.registerSource(
        media.source!,
        fileExtension: media.fileExtension,
      );
    }
    if (media.isLocalFile) {
      return _proxy.registerFile(media.url);
    }
    // Plain pass-through: the DVB-table stripping is a Chromecast-only
    // workaround; FCast receivers demux MPEG-TS natively.
    return _proxy.registerMedia(
      media.url,
      headers: media.httpHeaders,
      stripDvbTables: false,
    );
  }

  // ---------------------------------------------------------------------------
  // Playback controls
  // ---------------------------------------------------------------------------

  @override
  Future<void> play() async {
    _requireLoaded();
    CastLogger.info("FCast: PLAY");
    _sendFlatbuf(
      const FcastPlaybackStateChangedMessage(FcastPlaybackState.playing),
    );
  }

  @override
  Future<void> pause() async {
    _requireLoaded();
    CastLogger.info("FCast: PAUSE");
    _sendFlatbuf(
      const FcastPlaybackStateChangedMessage(FcastPlaybackState.paused),
    );
  }

  @override
  Future<void> stop() async {
    _requireLoaded();
    CastLogger.info("FCast: STOP");
    _hasLoadedMedia = false;
    // The receiver broadcasts PlaybackStateChanged(Idle) back, which
    // drives the session state; no local transition needed.
    _sendFlatbuf(const FcastStopPlaybackMessage());
  }

  @override
  Future<void> seek(Duration position) async {
    _requireLoaded();
    CastLogger.info("FCast: SEEK to ${position.inMilliseconds}ms");
    _sendFlatbuf(FcastProgressChangedMessage(position: position));
  }

  @override
  Future<void> setVolume(double volume) async {
    _requireLoaded();
    CastLogger.info("FCast: VOLUME $volume");
    _sendFlatbuf(FcastVolumeChangedMessage(volume));
  }

  @override
  Future<void> setSubtitle(CastSubtitle? subtitle) async {
    _requireLoaded();
    if (subtitle == null) {
      CastLogger.info("FCast: ChangeTrack disable subtitles");
      _sendFlatbuf(
        const FcastChangeTrackMessage(trackType: FcastTrackType.subtitle),
      );
      return;
    }

    // Look up the trackId the receiver assigned at LOAD time. Without the
    // TracksAvailable map we could not address the track at all.
    final trackId = _subtitleTrackIds[subtitle.url];
    if (trackId != null) {
      CastLogger.info(
        "FCast: ChangeTrack subtitle id=$trackId "
        '(label="${subtitle.label}")',
      );
      _sendFlatbuf(
        FcastChangeTrackMessage(
          trackType: FcastTrackType.subtitle,
          trackId: trackId,
        ),
      );
      return;
    }

    // Unknown subtitle: register it now and ask the receiver to select it
    // immediately. Recording the label first lets the TracksAvailable push
    // that follows teach us the receiver's track id for next time.
    CastLogger.warning(
      "FCast: setSubtitle called with subtitle whose URL is not in the "
      "loaded track list — registering and selecting it. "
      "url=${subtitle.url}",
    );
    _subtitleUrlsByLabel[subtitle.label] = subtitle.url;
    final proxyUrl = _proxy.registerSubtitle(subtitle.url);
    _sendFlatbuf(
      FcastAddSubtitleSourceMessage(
        url: proxyUrl,
        select: true,
        name: subtitle.label,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Keep-alive
  // ---------------------------------------------------------------------------

  void _startKeepalive() {
    _keepaliveTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _keepaliveTick(),
    );
  }

  void _stopKeepalive() {
    _keepaliveTimer?.cancel();
    _keepaliveTimer = null;
  }

  /// One second of the keep-alive clock: ping after [_ticksBeforePing]
  /// idle ticks and drop the session after twice that many with a ping
  /// unanswered, mirroring the reference session's advance().
  void _keepaliveTick() {
    _ticksSincePacket++;
    if (_ticksSincePacket < _ticksBeforePing) return;
    if (_waitingForPong) {
      if (_ticksSincePacket >= _ticksBeforePing * 2) {
        CastLogger.warning(
          "FCast: no pong within ${_ticksBeforePing * 2}s — dropping "
          "session",
        );
        _onSocketLost();
      }
      return;
    }
    _waitingForPong = true;
    _sendPacket(const FcastPacket(FcastOpcode.ping));
  }

  // ---------------------------------------------------------------------------
  // Inbound dispatch
  // ---------------------------------------------------------------------------

  void _handlePacket(FcastPacket packet) {
    // ANY inbound packet clears the idle counter and the pong wait.
    _ticksSincePacket = 0;
    _waitingForPong = false;
    switch (packet.opcode) {
      case FcastOpcode.version:
        break; // negotiated during connect
      case FcastOpcode.ping:
        _sendPacket(const FcastPacket(FcastOpcode.pong));
      case FcastOpcode.pong:
        break;
      case FcastOpcode.resource:
        break; // companion resources are not used
      case FcastOpcode.flatbuf:
        final body = packet.body;
        if (body != null) {
          _handleFlatbufMessage(body);
        }
    }
  }

  void _handleFlatbufMessage(Uint8List body) {
    final FcastMessage message;
    try {
      message = unpackFcastMessage(body);
    } catch (e) {
      CastLogger.warning("FCast: undecodable packet: $e");
      return;
    }
    switch (message) {
      case FcastPlaybackStateChangedMessage(:final state):
        _handlePlaybackState(state);
      case FcastProgressChangedMessage(:final position, :final duration):
        if (position != null) updatePosition(position);
        if (duration != null && duration != Duration.zero) {
          updateDuration(duration);
        }
      case FcastVolumeChangedMessage(:final volume):
        updateVolume(volume);
      case FcastTracksAvailableMessage(:final tracks):
        _handleTracksAvailable(tracks);
      case FcastErrorMessage(:final kind, :final packetNum):
        _handleErrorMessage(kind, packetNum);
      case FcastReceiverIntroductionMessage(:final deviceInfo):
        CastLogger.info(
          "FCast: receiver ${deviceInfo.displayName ?? "unknown"} "
          "(${deviceInfo.appName ?? "unknown"})",
        );
      case FcastCompanionHelloResponseMessage():
        // The reference receiver never sends this; ignore it if it arrives.
        break;
      default:
        CastLogger.debug("FCast: ignoring ${message.runtimeType}");
    }
  }

  void _handlePlaybackState(FcastPlaybackState state) {
    // The receiver's player drives the session. Ended maps to idle —
    // SessionState has no ended — and every push is guarded by the state
    // machine, so out-of-order or stale pushes are dropped, not applied.
    final target = switch (state) {
      FcastPlaybackState.idle => SessionState.idle,
      FcastPlaybackState.buffering => SessionState.buffering,
      FcastPlaybackState.playing => SessionState.playing,
      FcastPlaybackState.paused => SessionState.paused,
      FcastPlaybackState.ended => SessionState.idle,
    };
    if (!stateMachine.canTransitionTo(target)) {
      CastLogger.debug(
        "FCast: dropping $state push (invalid from ${stateMachine.state})",
      );
      return;
    }
    stateMachine.transitionTo(target);
    // A playable state means the in-flight load succeeded.
    final completer = _loadCompleter;
    if (completer != null &&
        !completer.isCompleted &&
        (target == SessionState.playing ||
            target == SessionState.buffering ||
            target == SessionState.paused)) {
      completer.complete();
    }
  }

  void _handleTracksAvailable(List<FcastMediaTrack> tracks) {
    for (final track in tracks) {
      final title = track.title;
      final id = track.id;
      if (title == null || id == null) continue;
      final url = _subtitleUrlsByLabel[title];
      if (url != null) {
        _subtitleTrackIds[url] = id;
      }
    }
  }

  void _handleErrorMessage(FcastErrorKind? kind, int? packetNum) {
    final label = kind?.name ?? "unknown";
    CastLogger.error("FCast: receiver error $label (packet $packetNum)");
    final completer = _loadCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.completeError(
        MediaLoadFailedException(
          "FCast receiver rejected the load: $label"
          "${packetNum != null ? " (packet $packetNum)" : ""}",
        ),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Disconnect
  // ---------------------------------------------------------------------------

  @override
  Future<void> disconnect() async {
    CastLogger.info("FCast: disconnecting from ${device.name}");
    _stopKeepalive();
    _isLoadingMedia = false;
    _hasLoadedMedia = false;
    _failPendingLoad("FCast session disconnected during load");
    _subtitleUrlsByLabel.clear();
    _subtitleTrackIds.clear();

    // Closing the TLS socket IS the disconnect — the protocol has no
    // goodbye packet.
    stateMachine.transitionTo(SessionState.disconnected);
    try {
      await Future.wait([
        _packetSubscription?.cancel() ?? Future.value(),
        _transport.close(),
        _proxy.stop(),
      ]).timeout(const Duration(seconds: 3), onTimeout: () => []);
    } catch (e) {
      CastLogger.warning("FCast: cleanup error during disconnect: $e");
    }
    _packetSubscription = null;
    CastLogger.info("FCast: disconnected from ${device.name}");
  }

  @override
  void dispose() {
    _stopKeepalive();
    _packetSubscription?.cancel();
    unawaited(_proxy.stop());
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  void _requireLoaded() {
    if (!_hasLoadedMedia) {
      throw StateError("No active media session. Call loadMedia() first.");
    }
  }

  /// Fails a load awaiting its first playable state, so a dropped
  /// connection or an explicit disconnect surfaces promptly instead of
  /// waiting out the load timeout.
  void _failPendingLoad(String message) {
    final completer = _loadCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.completeError(ConnectionLostException(message));
    }
    _loadCompleter = null;
  }

  /// Called when the connection drops unexpectedly (stream error, done,
  /// or an unanswered ping). Cleans up timers and transitions to
  /// disconnected so the UI can react.
  void _onSocketLost() {
    if (stateMachine.state == SessionState.disconnected) return;
    CastLogger.warning(
      "FCast: connection lost, transitioning to disconnected",
    );
    _stopKeepalive();
    _isLoadingMedia = false;
    _hasLoadedMedia = false;
    _failPendingLoad("FCast connection lost during load");
    stateMachine.transitionTo(SessionState.disconnected);
  }

  void _sendPacket(FcastPacket packet) {
    _transport.send(packet);
  }

  void _sendFlatbuf(FcastMessage message) {
    _transport.send(
      FcastPacket(FcastOpcode.flatbuf, packFcastMessage(message)),
    );
  }

  static String _contentTypeForMedia(CastMediaType type) {
    return switch (type) {
      CastMediaType.hls => "application/x-mpegURL",
      CastMediaType.mp4 => "video/mp4",
      CastMediaType.mkv => "video/x-matroska",
      CastMediaType.mpegTs => "video/mp2t",
    };
  }
}
