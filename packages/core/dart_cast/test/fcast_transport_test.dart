import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:dart_cast/dart_cast.dart";
import "package:dart_cast/src/protocols/fcast/fcast_framing.dart";
import "package:test/test.dart";

CastDevice _device(
  int port, {
  Map<String, String> metadata = const {"fp": "test-fingerprint"},
}) => CastDevice(
  id: "fcast-transport-test",
  name: "Loopback Receiver",
  protocol: CastProtocol.fcast,
  address: InternetAddress.loopbackIPv4,
  port: port,
  metadata: metadata,
);

/// Starts a loopback receiver that runs [script] on every incoming
/// connection and returns a device pointing at it.
Future<CastDevice> _startReceiver(
  Future<void> Function(Socket socket) script,
) async {
  final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  addTearDown(server.close);
  server.listen((socket) async {
    try {
      await script(socket);
    } catch (_) {
      // A script that fails mid-way leaves the client's connect() to
      // surface the broken connection; the test asserts on that.
    }
  });
  return _device(server.port);
}

/// Reads one complete frame from [socket] and cancels the read side once
/// it arrives — the socket stays writable for the rest of the script.
/// Completes with an empty list when the peer closes first.
Future<Uint8List> _readFrame(Socket socket) {
  final completer = Completer<Uint8List>();
  final bytes = BytesBuilder();
  late final StreamSubscription<Uint8List> subscription;
  subscription = socket.listen(
    (chunk) {
      bytes.add(chunk);
      final view = bytes.toBytes();
      if (view.length < 4) return;
      final size = ByteData.sublistView(view, 0, 4).getUint32(0, Endian.little);
      if (size == 0 || view.length < 4 + size) return;
      if (completer.isCompleted) return;
      unawaited(subscription.cancel());
      completer.complete(Uint8List.sublistView(view, 0, 4 + size));
    },
    onError: (Object _) {
      if (!completer.isCompleted) {
        completer.complete(Uint8List(0));
      }
    },
    onDone: () {
      if (!completer.isCompleted) {
        completer.complete(Uint8List(0));
      }
    },
  );
  return completer.future;
}

Uint8List _versionBody(String json) => Uint8List.fromList(utf8.encode(json));

void main() {
  group("version negotiation", () {
    test("sends its own Version{4} packet right after connecting", () async {
      final received = Completer<Uint8List>();
      final device = await _startReceiver((socket) async {
        received.complete(await _readFrame(socket));
        socket.add(buildFcastVersionPacket());
        await socket.flush();
        // Drop the connection: the client proceeds to the TLS upgrade,
        // which fails fast against a closed peer.
        await socket.close();
      });
      final transport = RealFcastTransport();
      addTearDown(transport.close);

      await expectLater(transport.connect(device), throwsA(anything));
      expect(await received.future, buildFcastVersionPacket());
    });

    test(
      "refuses a v3 offer from a device with a pinned fingerprint",
      () async {
        final device = await _startReceiver((socket) async {
          await _readFrame(socket);
          socket.add(
            buildFcastFrame(FcastOpcode.version, _versionBody('{"version":3}')),
          );
          await socket.flush();
        });
        final transport = RealFcastTransport();
        addTearDown(transport.close);

        await expectLater(
          transport.connect(device),
          throwsA(
            isA<ProtocolException>().having(
              (e) => e.message,
              "message",
              allOf(contains("v3"), contains("refusing insecure downgrade")),
            ),
          ),
        );
      },
    );

    test(
      "refuses a v2 offer when the device advertises no fingerprint",
      () async {
        final device = await _startReceiver((socket) async {
          await _readFrame(socket);
          socket.add(
            buildFcastFrame(FcastOpcode.version, _versionBody('{"version":2}')),
          );
          await socket.flush();
        });
        final transport = RealFcastTransport();
        addTearDown(transport.close);

        await expectLater(
          transport.connect(_device(device.port, metadata: const {})),
          throwsA(
            isA<ProtocolException>().having(
              (e) => e.message,
              "message",
              allOf(contains("v2"), contains("only v4 is supported")),
            ),
          ),
        );
      },
    );

    test("rejects a Version packet whose body is not valid JSON", () async {
      final device = await _startReceiver((socket) async {
        await _readFrame(socket);
        socket.add(
          buildFcastFrame(FcastOpcode.version, _versionBody("not json")),
        );
        await socket.flush();
      });
      final transport = RealFcastTransport();
      addTearDown(transport.close);

      await expectLater(
        transport.connect(device),
        throwsA(
          isA<ProtocolException>().having(
            (e) => e.message,
            "message",
            contains("not valid JSON"),
          ),
        ),
      );
    });

    test("rejects a Version body that is not a JSON object", () async {
      final device = await _startReceiver((socket) async {
        await _readFrame(socket);
        socket.add(buildFcastFrame(FcastOpcode.version, _versionBody("[1,2]")));
        await socket.flush();
      });
      final transport = RealFcastTransport();
      addTearDown(transport.close);

      await expectLater(
        transport.connect(device),
        throwsA(
          isA<ProtocolException>().having(
            (e) => e.message,
            "message",
            contains("not a JSON object"),
          ),
        ),
      );
    });

    test(
      "rejects a Version body whose version field is not an integer",
      () async {
        final device = await _startReceiver((socket) async {
          await _readFrame(socket);
          socket.add(
            buildFcastFrame(
              FcastOpcode.version,
              _versionBody('{"version":"4"}'),
            ),
          );
          await socket.flush();
        });
        final transport = RealFcastTransport();
        addTearDown(transport.close);

        await expectLater(
          transport.connect(device),
          throwsA(
            isA<ProtocolException>().having(
              (e) => e.message,
              "message",
              contains("integer version field"),
            ),
          ),
        );
      },
    );

    test("refuses a non-Version packet before the TLS upgrade", () async {
      final device = await _startReceiver((socket) async {
        await _readFrame(socket);
        socket.add(buildFcastFrame(FcastOpcode.ping));
        await socket.flush();
      });
      final transport = RealFcastTransport();
      addTearDown(transport.close);

      await expectLater(
        transport.connect(device),
        throwsA(
          isA<ProtocolException>().having(
            (e) => e.message,
            "message",
            contains("sent ping before the TLS upgrade"),
          ),
        ),
      );
    });

    test("fails when the receiver closes during negotiation", () async {
      final device = await _startReceiver((socket) async {
        // Drain the client's Version{4} first so the close is a clean
        // FIN, not a reset over unread data.
        await _readFrame(socket);
        await socket.close();
      });
      final transport = RealFcastTransport();
      addTearDown(transport.close);

      await expectLater(
        transport.connect(device),
        throwsA(
          isA<ProtocolException>().having(
            (e) => e.message,
            "message",
            contains("closed the connection during version negotiation"),
          ),
        ),
      );
    });

    test("fails on a malformed frame during negotiation", () async {
      final device = await _startReceiver((socket) async {
        // A size field of zero leaves no room for an opcode.
        socket.add(Uint8List(5));
        await socket.flush();
      });
      final transport = RealFcastTransport();
      addTearDown(transport.close);

      await expectLater(
        transport.connect(device),
        throwsA(
          isA<ProtocolException>().having(
            (e) => e.message,
            "message",
            contains("size 0"),
          ),
        ),
      );
    });

    test("surfaces a refused TCP connect", () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = server.port;
      await server.close();
      final transport = RealFcastTransport();
      addTearDown(transport.close);

      await expectLater(
        transport.connect(_device(port)),
        throwsA(isA<SocketException>()),
      );
    });
  });

  group("send and close", () {
    test("send throws before connect and the packet stream exists", () {
      final transport = RealFcastTransport();
      addTearDown(transport.close);

      expect(transport.packets, isNotNull);
      expect(
        () => transport.send(const FcastPacket(FcastOpcode.ping)),
        throwsStateError,
      );
    });

    test("closing before connecting is safe, and safe twice", () async {
      final transport = RealFcastTransport();

      await transport.close();
      await transport.close();

      await expectLater(transport.packets, emitsDone);
    });
  });
}
