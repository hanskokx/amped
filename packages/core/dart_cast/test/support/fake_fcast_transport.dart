import "dart:async";

import "package:dart_cast/src/core/cast_device.dart";
import "package:dart_cast/src/protocols/fcast/fcast_codec.dart";
import "package:dart_cast/src/protocols/fcast/fcast_framing.dart";
import "package:dart_cast/src/protocols/fcast/fcast_schema.dart";
import "package:dart_cast/src/protocols/fcast/fcast_transport.dart";

/// Packs [message] into a FlatBuffers-opcode packet, the shape the session's
/// test seam sends and receives.
FcastPacket fcastFlatbuf(FcastMessage message) => FcastPacket(
  FcastOpcode.flatbuf,
  packFcastMessage(message),
);

/// A stand-in for [FcastTransport] plus a scriptable receiver.
///
/// Outbound packets are recorded in [sent]; inbound packets travel through
/// the [emit] helpers. The default receiver answers a `Load` with
/// `PlaybackStateChanged(Playing)`, mirroring the FCast receiver's
/// auto-play; override [onLoad] to script other behaviour.
class FakeFcastTransport implements FcastTransport {
  final StreamController<FcastPacket> _packets =
      StreamController<FcastPacket>.broadcast();

  /// Every packet the session sent, in order.
  final List<FcastPacket> sent = [];

  /// The device [connect] was called with, or null before connecting.
  CastDevice? connectedDevice;

  /// Number of [connect] calls.
  int connectCalls = 0;

  /// Number of [close] calls.
  int closeCalls = 0;

  /// Whether [close] was called.
  bool closed = false;

  /// When true, [connect] throws [connectError] instead of connecting.
  bool throwOnConnect = false;

  /// The error [throwOnConnect] throws.
  Object connectError = StateError("fake connect failure");

  /// When true, [close] throws [closeError] instead of closing.
  bool throwOnClose = false;

  /// The error [throwOnClose] throws.
  Object closeError = StateError("fake close failure");

  /// How to answer a `Load`. Receives the decoded load and returns the
  /// packets to deliver (null = stay silent, like a receiver that never
  /// acknowledges).
  List<FcastPacket>? Function(FcastLoadMessage load)? onLoad;

  /// When true, every ping the session sends gets an immediate pong, so
  /// the keep-alive never drops the session. Off by default: the drop is
  /// behaviour worth testing.
  bool autoPong = false;

  /// The packets received after the handshake, in arrival order.
  @override
  Stream<FcastPacket> get packets => _packets.stream;

  @override
  Future<void> connect(CastDevice device) async {
    connectCalls++;
    connectedDevice = device;
    // The fake throws whatever the test assigns, so a connect failure can
    // look like the real thing — an Exception, like SocketException.
    // ignore: only_throw_errors
    if (throwOnConnect) throw connectError;
  }

  @override
  void send(FcastPacket packet) {
    sent.add(packet);
    if (packet.opcode == FcastOpcode.ping && autoPong) {
      // A receiver with a working keep-alive answers every ping; without
      // this the session would drop a long test at the keep-alive limit.
      emit(const FcastPacket(FcastOpcode.pong));
    }
    final body = packet.body;
    if (packet.opcode != FcastOpcode.flatbuf || body == null) return;
    final message = unpackFcastMessage(body);
    if (message is FcastLoadMessage) {
      final replies =
          onLoad != null
              ? onLoad!(message)
              : [
                fcastFlatbuf(
                  const FcastPlaybackStateChangedMessage(
                    FcastPlaybackState.playing,
                  ),
                ),
              ];
      if (replies != null) {
        Future.microtask(() {
          for (final reply in replies) {
            emit(reply);
          }
        });
      }
    }
  }

  @override
  Future<void> close() async {
    closeCalls++;
    // The fake throws whatever the test assigns, so a failed close can
    // look like the real thing — an Exception, like a socket in a bad
    // state.
    // ignore: only_throw_errors
    if (throwOnClose) throw closeError;
    closed = true;
    await _packets.close();
  }

  /// Delivers [packet] to the session as an inbound packet.
  void emit(FcastPacket packet) => _packets.add(packet);

  /// Delivers [message] packed as a FlatBuffers packet.
  void emitMessage(FcastMessage message) => emit(fcastFlatbuf(message));

  /// Delivers a playback-state push, like the receiver's player does.
  void emitPlaybackState(FcastPlaybackState state) => emitMessage(
    FcastPlaybackStateChangedMessage(state),
  );

  /// Delivers a volume push, like the receiver's post-upgrade seed.
  void emitVolume(double volume) =>
      emitMessage(FcastVolumeChangedMessage(volume));

  /// Delivers a progress push.
  void emitProgress({Duration? position, Duration? duration}) => emitMessage(
    FcastProgressChangedMessage(position: position, duration: duration),
  );

  /// Delivers the receiver's post-upgrade introduction.
  void emitReceiverIntroduction({
    String displayName = "Fake Receiver",
    String appName = "fcast-rs",
  }) => emitMessage(
    FcastReceiverIntroductionMessage(
      FcastDeviceInfo(displayName: displayName, appName: appName),
    ),
  );

  /// Delivers a track-catalog push.
  void emitTracks(List<FcastMediaTrack> tracks) =>
      emitMessage(FcastTracksAvailableMessage(tracks));

  /// Delivers a receiver error.
  void emitError(FcastErrorKind kind, {int? packetNum}) => emitMessage(
    FcastErrorMessage(kind: kind, packetNum: packetNum),
  );

  /// Delivers an empty ping, like the receiver's keep-alive.
  void emitPing() => emit(const FcastPacket(FcastOpcode.ping));

  /// Ends the packet stream without closing the transport — the session
  /// sees it as a lost connection.
  void loseConnection() => _packets.close();

  /// Delivers [error] on the packet stream, like a socket that broke
  /// mid-read instead of closing cleanly.
  void emitStreamError(Object error) => _packets.addError(error);

  /// The FlatBuffers messages the session sent, in order.
  List<FcastMessage> get sentMessages =>
      sentMessagesOf(sent.where((p) => p.opcode == FcastOpcode.flatbuf));

  /// Decodes the FlatBuffers bodies of [packets].
  static List<FcastMessage> sentMessagesOf(Iterable<FcastPacket> packets) =>
      packets
          .where((p) => p.opcode == FcastOpcode.flatbuf && p.body != null)
          .map((p) => unpackFcastMessage(p.body!))
          .toList();

  /// The sent messages of union type [type], in order.
  List<FcastMessage> sentMessagesOfType(FcastMessageType type) =>
      sentMessages.where((m) => _typeOf(m) == type).toList();
}

/// The union type id of [message], for filtering sent messages.
FcastMessageType _typeOf(FcastMessage message) => switch (message) {
  FcastLoadMessage() => FcastMessageType.load,
  FcastProgressChangedMessage() => FcastMessageType.progressChanged,
  FcastVolumeChangedMessage() => FcastMessageType.volumeChanged,
  FcastPlaybackStateChangedMessage() => FcastMessageType.playbackStateChanged,
  FcastSpeedChangedMessage() => FcastMessageType.speedChanged,
  FcastSenderIntroductionMessage() => FcastMessageType.senderIntroduction,
  FcastReceiverIntroductionMessage() => FcastMessageType.receiverIntroduction,
  FcastStopPlaybackMessage() => FcastMessageType.stopPlayback,
  FcastAddSubtitleSourceMessage() => FcastMessageType.addSubtitleSource,
  FcastSetProgressUpdateIntervalMessage() =>
    FcastMessageType.setProgressUpdateInterval,
  FcastCompanionHelloRequestMessage() => FcastMessageType.companionHelloRequest,
  FcastCompanionHelloResponseMessage() =>
    FcastMessageType.companionHelloResponse,
  FcastErrorMessage() => FcastMessageType.error,
  FcastTracksAvailableMessage() => FcastMessageType.tracksAvailable,
  FcastChangeTrackMessage() => FcastMessageType.changeTrack,
  FcastUnknownMessage(:final type) =>
    FcastMessageType.fromValue(type) ?? FcastMessageType.none,
};
