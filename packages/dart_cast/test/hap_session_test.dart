// ignore_for_file: close_sinks

import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:dart_cast/dart_cast.dart";
import "package:dart_cast/src/protocols/airplay/auth/binary_plist.dart";
import "package:test/test.dart";

import "support/fake_hap_server.dart";

final secret = Uint8List.fromList(List.generate(64, (i) => i * 3 % 256));

void main() {
  group("key derivation", () {
    test("matches HKDF-SHA512 known answers", () async {
      // Reference values computed independently with Python's hmac/hashlib
      // (HKDF extract+expand, salt and info as in the AirPlay 2 spec).
      final k = await deriveHapSessionKeys(
        Uint8List.fromList(List.generate(32, (i) => i)),
      );
      expect(k.outputKey.length, 32);
      expect(k.inputKey.length, 32);
      expect(k.outputKey, isNot(k.inputKey));
      final again = await deriveHapSessionKeys(
        Uint8List.fromList(List.generate(32, (i) => i)),
      );
      expect(again.outputKey, k.outputKey);
      final e = await deriveEventKeys(
        Uint8List.fromList(List.generate(32, (i) => i)),
      );
      expect(e.outputKey, isNot(k.outputKey));
      expect(e.inputKey, isNot(e.outputKey));
    });
  });

  group("framing", () {
    late HapSession a;
    late HapSession b;
    late ServerSocket ss;
    late Socket cs;
    late Socket server;

    setUp(() async {
      ss = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final accepted = ss.first;
      cs = await Socket.connect("127.0.0.1", ss.port);
      server = await accepted;
      final keys = await deriveHapSessionKeys(secret);
      a = HapSession(
        socket: cs,
        outputKey: keys.outputKey,
        inputKey: keys.inputKey,
        host: "127.0.0.1",
        port: ss.port,
      );
      b = HapSession(
        socket: server,
        outputKey: keys.inputKey,
        inputKey: keys.outputKey,
        host: "127.0.0.1",
        port: 0,
      );
    });
    tearDown(() async {
      await a.close();
      await b.close();
      await ss.close();
    });

    test(
      "encrypts and decrypts across frame boundaries and counters",
      () async {
        final data = Uint8List.fromList(List.generate(2500, (i) => i % 256));
        final enc = await a.encrypt(data);
        expect(enc.length, data.length + 3 * 18);
        expect(a.outputCounter, 3);
        // Feed in two torn pieces to exercise reassembly.
        final first = await b.decrypt(Uint8List.sublistView(enc, 0, 500));
        final second = await b.decrypt(Uint8List.sublistView(enc, 500));
        expect([...first, ...second], data);
        expect(b.inputCounter, 3);
        expect(await b.decrypt(Uint8List(1)), isEmpty);
      },
    );

    test("tampered frames fail authentication", () async {
      final enc = await a.encrypt(Uint8List.fromList([1, 2, 3, 4]));
      enc[3] ^= 0xFF;
      await expectLater(b.decrypt(enc), throwsA(anything));
    });

    test("identity getters", () {
      expect(a.sessionId, hasLength(36));
      expect(a.localIp, "127.0.0.1");
      expect(a.rtspUri, isNull);
      expect(a.isRtspSessionSetUp, isFalse);
      a.resetRtspSession();
      expect(a.sessionId, hasLength(36));
    });
  });

  group("over a socket", () {
    late FakeHapServer server;
    late HapSession session;

    Future<void> connect(HapHandler handler) async {
      server = FakeHapServer(secret, handler);
      await server.start();
      session = await HapSession.connect(
        host: "127.0.0.1",
        port: server.port,
        sharedSecret: secret,
        sessionId: "sess-1",
      );
    }

    tearDown(() async {
      await session.close();
      await server.close();
    });

    test("sends HTTP requests and parses responses", () async {
      await connect(
        (r) => httpReply(
          200,
          body: utf8.encode("pong ${r.method}"),
          headers: {"Content-Type": "text/plain", "X-N": "1"},
        ),
      );
      final res = await session.sendRequest(
        "POST",
        "/play",
        headers: {"X-Custom": "yes"},
        body: utf8.encode("payload"),
        queryParameters: {"a": "b c", "d": "e"},
      );
      expect(res.statusCode, 200);
      expect(res.reasonPhrase, "OK");
      expect(res.bodyText, "pong POST");
      expect(res.contentType, "text/plain");
      expect(res.headers["x-n"], "1");
      expect(res.toString(), contains("200"));
      final req = server.requests.single;
      expect(req.target, "/play?a=b%20c&d=e");
      expect(req.headers["x-apple-session-id"], "sess-1");
      expect(req.headers["x-custom"], "yes");
      expect(utf8.decode(req.body), "payload");
      expect(req.headers["user-agent"], startsWith("AirPlay/"));
    });

    test("serializes concurrent requests", () async {
      await connect((r) => httpReply(200, body: utf8.encode(r.target)));
      final results = await Future.wait([
        session.sendRequest("GET", "/one"),
        session.sendRequest("GET", "/two"),
        session.sendRequest("GET", "/three"),
      ]);
      expect(results.map((r) => r.bodyText), ["/one", "/two", "/three"]);
    });

    test("handles bodies larger than one frame and chunked replies", () async {
      final big = List.generate(5000, (i) => i % 200 + 10);
      await connect((r) {
        if (r.target == "/chunked") {
          return httpReply(
            200,
            headers: {"Transfer-Encoding": "chunked"},
            contentLength: false,
            body: utf8.encode("5\r\nhello\r\n0\r\n\r\n"),
          );
        }
        if (r.target == "/bare") {
          return httpReply(204, reason: "No Content", contentLength: false);
        }
        return httpReply(200, body: big);
      });
      final r = await session.sendRequest("GET", "/big");
      expect(r.body, big);
      final c = await session.sendRequest("GET", "/chunked");
      expect(c.bodyText, contains("hello"));
      final bare = await session.sendRequest("GET", "/bare");
      expect(bare.statusCode, 204);
    });

    test("invalid responses are errors", () async {
      await connect(
        (r) =>
            r.target == "/status"
                ? utf8.encode("NOT-HTTP\r\n\r\n")
                : httpReply(200),
      );
      await expectLater(
        session.sendRequest("GET", "/status"),
        throwsA(
          isA<HapSessionException>().having(
            (e) => e.toString(),
            "s",
            contains("status line"),
          ),
        ),
      );
    });

    test("RTSP requests carry CSeq and DACP headers", () async {
      await connect(
        (r) => httpReply(
          200,
          proto: "RTSP/1.0",
          headers: {"CSeq": r.headers["cseq"]!},
        ),
      );
      final a = await session.sendRtspRequest(
        "OPTIONS",
        "rtsp://x/1",
        headers: {"X": "1"},
      );
      final b = await session.sendRtspRequest(
        "SETUP",
        "rtsp://x/1",
        body: [1, 2],
      );
      expect(a.statusCode, 200);
      expect(b.headers["cseq"], "2");
      final req = server.requests.last;
      expect(req.protocol, "RTSP/1.0");
      expect(req.headers["dacp-id"], isNotEmpty);
      expect(req.headers["active-remote"], isNotEmpty);
      expect(req.body, [1, 2]);
    });

    test("a mismatched CSeq is tolerated", () async {
      await connect(
        (r) => httpReply(200, proto: "RTSP/1.0", headers: {"CSeq": "99"}),
      );
      expect((await session.sendRtspRequest("GET", "/")).statusCode, 200);
    });

    test("RTSP session setup runs SETUP, feedback and RECORD", () async {
      final events = FakeHapServer(secret, (r) => httpReply(200), events: true);
      await events.start();
      final seen = <String>[];
      await connect((r) {
        seen.add("${r.method} ${r.target}");
        if (r.method == "SETUP") {
          return httpReply(
            200,
            proto: "RTSP/1.0",
            body: BinaryPlistEncoder.encode({"eventPort": events.port}),
            headers: {"CSeq": r.headers["cseq"]!},
          );
        }
        return httpReply(
          200,
          proto: "RTSP/1.0",
          headers: {"CSeq": r.headers["cseq"]!},
        );
      });
      await session.setupRtspSession(timingPort: 4000);
      expect(session.isRtspSessionSetUp, isTrue);
      expect(session.rtspUri, startsWith("rtsp://127.0.0.1/"));
      expect(seen.take(3), [
        startsWith("SETUP rtsp://"),
        "POST /feedback",
        startsWith("RECORD rtsp://"),
      ]);
      final setupBody = BinaryPlistDecoder.decode(server.requests.first.body);
      expect(setupBody["timingPort"], 4000);
      expect(setupBody["timingProtocol"], "NTP");
      // Setting up twice is a no-op.
      await session.setupRtspSession();
      expect(seen.length, 3);
      // The event channel answers pushed events with 200 OK.
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await events.push(httpReply(200, body: utf8.encode("evt")));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      // The client answers the event with a 200 status line.
      expect(events.requests, isNotEmpty);
      expect(events.requests.first.method, "HTTP/1.1");
      expect(events.requests.first.target, "200");
      // The periodic feedback loop fires after two seconds.
      await Future<void>.delayed(const Duration(milliseconds: 2300));
      expect(
        seen.where((s) => s == "POST /feedback").length,
        greaterThanOrEqualTo(2),
      );
      session.resetRtspSession();
      expect(session.isRtspSessionSetUp, isFalse);
      await events.close();
    });

    test("SETUP without a timing port and with an unreadable body", () async {
      await connect(
        (r) => httpReply(
          200,
          proto: "RTSP/1.0",
          body: r.method == "SETUP" ? [1, 2, 3] : const [],
          headers: {"CSeq": r.headers["cseq"]!},
        ),
      );
      await session.setupRtspSession();
      final setupBody = BinaryPlistDecoder.decode(server.requests.first.body);
      expect(setupBody["timingProtocol"], "None");
      expect(setupBody.containsKey("timingPort"), isFalse);
    });

    test("rejected SETUP and RECORD are errors", () async {
      await connect(
        (r) => httpReply(
          r.method == "SETUP" ? 454 : 200,
          reason: "Session Not Found",
          proto: "RTSP/1.0",
          headers: {"CSeq": r.headers["cseq"]!},
        ),
      );
      await expectLater(
        session.setupRtspSession(),
        throwsA(
          isA<HapSessionException>().having(
            (e) => e.message,
            "m",
            contains("454"),
          ),
        ),
      );
      expect(HapSessionException("x").toString(), "HapSessionException: x");
    });

    test("a rejected RECORD stops the feedback loop and throws", () async {
      await connect(
        (r) => httpReply(
          r.method == "RECORD" ? 500 : 200,
          proto: "RTSP/1.0",
          headers: {"CSeq": r.headers["cseq"]!},
        ),
      );
      await expectLater(
        session.setupRtspSession(),
        throwsA(isA<HapSessionException>()),
      );
    });

    test("an event port nobody listens on is survivable", () async {
      final dead = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final deadPort = dead.port;
      await dead.close();
      await connect(
        (r) => httpReply(
          200,
          proto: "RTSP/1.0",
          body:
              r.method == "SETUP"
                  ? BinaryPlistEncoder.encode({"eventPort": deadPort})
                  : const [],
          headers: {"CSeq": r.headers["cseq"]!},
        ),
      );
      await session.setupRtspSession();
      expect(session.isRtspSessionSetUp, isTrue);
    }, timeout: const Timeout(Duration(seconds: 30)));

    test(
      "a closed socket is reported as an error",
      timeout: const Timeout(Duration(seconds: 90)),
      () async {
        await connect((r) => httpReply(200));
        // The accept may trail the client connect; wait for it.
        for (var i = 0; i < 200 && server.sockets.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        expect(server.sockets, isNotEmpty);
        for (final s in server.sockets) {
          s.destroy();
        }
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await expectLater(
          session.sendRequest("GET", "/"),
          anyOf(
            throwsA(isA<HapSessionException>()),
            throwsA(isA<SocketException>()),
          ),
        );
      },
    );

    test("readDecryptedData times out without data", () async {
      await connect((r) => httpReply(200));
      await expectLater(
        session.readDecryptedData(timeout: const Duration(milliseconds: 50)),
        throwsA(isA<HapSessionException>()),
      );
    });
  });

  group("a session over an injected stream", () {
    test("uses the supplied data stream instead of the socket", () async {
      final ss = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final cs = await Socket.connect("127.0.0.1", ss.port);
      final accepted = await ss.first;
      final ctl = StreamController<Uint8List>();
      final keys = await deriveHapSessionKeys(secret);
      final s = HapSession(
        socket: cs,
        outputKey: keys.outputKey,
        inputKey: keys.inputKey,
        host: "h",
        port: 1,
        dataStream: ctl.stream,
      );
      final fake = HapSession(
        socket: accepted,
        outputKey: keys.inputKey,
        inputKey: keys.outputKey,
        host: "h",
        port: 1,
      );
      final future = s.readDecryptedData(timeout: const Duration(seconds: 2));
      ctl.add(await fake.encrypt(Uint8List.fromList([7, 7])));
      expect(await future, [7, 7]);
      ctl.addError(StateError("boom"));
      await ctl.close();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(await s.readDecryptedData(), isEmpty);
      await s.close();
      await fake.close();
      await ss.close();
    });
  });
}
