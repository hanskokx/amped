/// FcastTransport — the byte-level seam under the FCast session.
///
/// The real implementation owns the TCP connect, the Version{4} exchange
/// and the TLS client upgrade with SPKI fingerprint pinning; tests
/// substitute an in-process fake that speaks [FcastPacket]s.
library;

import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "../../core/cast_device.dart";
import "../../core/cast_exceptions.dart";
import "../../utils/logger.dart";
import "fcast_framing.dart";
import "spki.dart";

/// How long each phase of the handshake (TCP, version, TLS) may take.
const Duration fcastHandshakeTimeout = Duration(seconds: 10);

/// The byte-level transport an FCast session runs over.
///
/// [connect] performs everything up to and including the TLS upgrade;
/// afterwards [packets] yields decoded inbound packets and [send] writes
/// one outbound packet.
abstract class FcastTransport {
  /// Connects to [device]: TCP connect, Version{4} exchange, and the TLS
  /// client upgrade with SPKI fingerprint pinning against the device's
  /// `fp` metadata.
  ///
  /// Throws a [ProtocolException] when the version negotiation or the
  /// certificate pin fails, and an [Exception] when the connection itself
  /// fails.
  Future<void> connect(CastDevice device);

  /// The packets received after the handshake, in arrival order.
  Stream<FcastPacket> get packets;

  /// Sends one packet; the transport frames it.
  void send(FcastPacket packet);

  /// Closes the connection and releases the socket. Safe to call more
  /// than once and safe to call when [connect] never completed.
  Future<void> close();
}

/// The real [FcastTransport]: TCP + Version{4} + TLS 1.3 with SPKI pin.
///
/// Mirrors the reference sender's handshake: both peers send their
/// Version{4} packet right after the TCP connect, each upgrades to TLS on
/// receiving the peer's Version{4} (the sender is the TLS client and uses
/// the peer IP as the server name), and the receiver's self-signed
/// certificate is pinned by the base64 SHA-256 of its SPKI, advertised in
/// the mDNS `fp` TXT record.
///
/// Not exported from the package barrel — [FcastSession] constructs it by
/// default and tests substitute a fake [FcastTransport].
class RealFcastTransport implements FcastTransport {
  final FcastFrameDecoder _decoder = FcastFrameDecoder();
  final StreamController<FcastPacket> _packets =
      StreamController<FcastPacket>.broadcast();

  Socket? _socket;
  SecureSocket? _secure;

  /// The subscription on the plaintext socket. Paused (never cancelled)
  /// before the TLS upgrade takes the raw socket over.
  StreamSubscription<Uint8List>? _plaintextSubscription;

  /// The subscription on the TLS socket once the upgrade succeeded.
  StreamSubscription<Uint8List>? _subscription;

  @override
  Future<void> connect(CastDevice device) async {
    final expectedFingerprint = device.metadata["fp"];

    // 1. TCP connect.
    final socket = await Socket.connect(
      device.address,
      device.port,
    ).timeout(fcastHandshakeTimeout);
    _socket = socket;

    // 2. Send our Version{4}; the receiver sends its own unprompted.
    socket.add(buildFcastVersionPacket());
    await socket.flush();

    // 3. Wait for the receiver's Version{4}, then verify it. A device we
    //    hold a fingerprint for is known to support v4, so anything lower
    //    is a deliberate downgrade and is refused exactly as the reference
    //    sender refuses it.
    try {
      final versionPacket = await _waitForVersionPacket(socket);
      final versionBody = versionPacket.body;
      if (versionBody == null) {
        throw ProtocolException(
          "FCast receiver sent a Version packet with no body",
          CastProtocol.fcast,
        );
      }
      final offeredVersion = _parseVersionBody(versionBody);
      if (offeredVersion != 4) {
        final detail =
            expectedFingerprint != null
                ? "refusing insecure downgrade"
                : "only v4 is supported";
        throw ProtocolException(
          "FCast receiver offered v$offeredVersion — $detail",
          CastProtocol.fcast,
        );
      }
    } catch (e) {
      await _closeQuietly();
      rethrow;
    }

    // 5. TLS client upgrade. Pause — never cancel — the plaintext
    //    subscription: SecureSocket.secure detaches the socket's internal
    //    raw subscription and takes it over, while cancelling the user-
    //    facing one would shut the raw socket down mid-handshake. The
    //    Socket object is consumed by the call; the returned SecureSocket
    //    is the channel to listen on.
    _plaintextSubscription?.pause();
    try {
      _secure = await SecureSocket.secure(
        socket,
        host: device.address.address,
        onBadCertificate:
            (cert) => _verifyCertificate(cert, expectedFingerprint),
      ).timeout(fcastHandshakeTimeout);
    } catch (e) {
      await _closeQuietly();
      rethrow;
    }

    // 6. Belt and braces: a certificate that passes system trust never
    //    reaches onBadCertificate, so verify the pin on the finished
    //    handshake too.
    final peerCertificate = _secure!.peerCertificate;
    if (expectedFingerprint != null && peerCertificate != null) {
      final actual = computeSpkiFingerprint(peerCertificate.der);
      if (actual != expectedFingerprint) {
        CastLogger.error(
          "FCast: certificate pin mismatch after handshake — expected "
          "$expectedFingerprint, got $actual",
        );
        await _closeQuietly();
        throw ProtocolException(
          "FCast certificate pin mismatch",
          CastProtocol.fcast,
        );
      }
    }

    // 7. From here on the channel is the SecureSocket. The plaintext
    //    subscription is paused and inert — its raw socket now belongs to
    //    the TLS layer — so it is kept only to be cancelled on close.
    _plaintextSubscription = null;
    _subscription = _secure!.listen(
      _onSecureData,
      onError: _packets.addError,
      onDone: _packets.close,
    );
    CastLogger.debug("FCast: TLS upgrade complete, pin verified");
  }

  @override
  Stream<FcastPacket> get packets => _packets.stream;

  @override
  void send(FcastPacket packet) {
    final secure = _secure;
    if (secure == null) {
      throw StateError("FCast transport is not connected");
    }
    secure.add(buildFcastFrame(packet.opcode, packet.body));
  }

  @override
  Future<void> close() async {
    await _swallow("cancel packet subscription", _subscription?.cancel());
    _subscription = null;
    await _swallow(
      "cancel plaintext subscription",
      _plaintextSubscription?.cancel(),
    );
    _plaintextSubscription = null;

    // Closing the TLS socket tears down the TCP connection underneath;
    // the plaintext Socket was consumed by the upgrade, so it only needs
    // closing when the TLS upgrade never happened.
    if (_secure != null) {
      await _swallow("close TLS socket", _secure!.close());
      _secure = null;
    } else if (_socket != null) {
      await _swallow("close TCP socket", _socket!.close());
      _socket = null;
    }
    await _packets.close();
  }

  /// Waits for the receiver's Version{4} packet on the plaintext socket,
  /// feeding the frame decoder and pausing the subscription once it
  /// arrives.
  Future<FcastPacket> _waitForVersionPacket(Socket socket) {
    final completer = Completer<FcastPacket>();
    _plaintextSubscription = socket.listen(
      (chunk) {
        final List<FcastPacket> frames;
        try {
          frames = _decoder.add(chunk);
        } catch (e) {
          if (!completer.isCompleted) completer.completeError(e);
          return;
        }
        for (final frame in frames) {
          if (completer.isCompleted) break;
          if (frame.opcode != FcastOpcode.version) {
            completer.completeError(
              ProtocolException(
                "FCast receiver sent ${frame.opcode.name} before the TLS "
                "upgrade",
                CastProtocol.fcast,
              ),
            );
            continue;
          }
          completer.complete(frame);
          // Pause — never cancel — so the TLS upgrade can take the raw
          // socket over without a shutdown racing the handshake.
          _plaintextSubscription?.pause();
        }
      },
      onError: (Object error) {
        if (!completer.isCompleted) completer.completeError(error);
      },
      onDone: () {
        if (!completer.isCompleted) {
          completer.completeError(
            ProtocolException(
              "FCast receiver closed the connection during version "
              "negotiation",
              CastProtocol.fcast,
            ),
          );
        }
      },
    );
    return completer.future.timeout(
      fcastHandshakeTimeout,
      onTimeout: () {
        throw ProtocolException(
          "FCast version negotiation timed out",
          CastProtocol.fcast,
        );
      },
    );
  }

  /// Feeds the post-upgrade TLS stream into the frame decoder.
  void _onSecureData(Uint8List chunk) {
    try {
      for (final packet in _decoder.add(chunk)) {
        _packets.add(packet);
      }
    } catch (e) {
      _packets.addError(e);
    }
  }

  /// Parses the version number out of a Version packet's JSON body.
  int _parseVersionBody(Uint8List body) {
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(body));
    } catch (e) {
      throw ProtocolException(
        "FCast version packet body is not valid JSON: $e",
        CastProtocol.fcast,
      );
    }
    if (decoded is! Map<String, dynamic> || decoded["version"] is! int) {
      throw ProtocolException(
        "FCast version packet body is not a JSON object with an integer "
        "version field",
        CastProtocol.fcast,
      );
    }
    return decoded["version"] as int;
  }

  /// The `onBadCertificate` callback: accepts the receiver's self-signed
  /// certificate only when its SPKI fingerprint matches the pinned one
  /// from the mDNS `fp` record. Synchronous by API contract, so the
  /// fingerprint computation is synchronous too.
  bool _verifyCertificate(X509Certificate cert, String? expected) {
    if (expected == null) {
      CastLogger.warning(
        "FCast: rejecting certificate — the device advertises no 'fp' "
        "fingerprint to pin against",
      );
      return false;
    }
    final String actual;
    try {
      actual = computeSpkiFingerprint(cert.der);
    } catch (e) {
      CastLogger.error("FCast: SPKI extraction failed: $e");
      return false;
    }
    if (actual != expected) {
      CastLogger.error(
        "FCast: certificate pin mismatch — expected $expected, got $actual",
      );
      return false;
    }
    return true;
  }

  /// Closes whatever the handshake left open, ignoring errors.
  Future<void> _closeQuietly() async {
    final subscription = _plaintextSubscription;
    _plaintextSubscription = null;
    final socket = _socket;
    _socket = null;
    try {
      await subscription?.cancel();
    } catch (_) {
      // Best-effort teardown; the error is not actionable.
    }
    try {
      await socket?.close();
    } catch (_) {
      // Best-effort teardown; the error is not actionable.
    }
  }

  /// Awaits [future], logging (not propagating) failures — used during
  /// teardown, where a socket that is already gone is the expected case.
  Future<void> _swallow(String what, Future<void>? future) async {
    if (future == null) return;
    try {
      await future;
    } catch (e) {
      CastLogger.debug("FCast: $what failed: $e");
    }
  }
}
