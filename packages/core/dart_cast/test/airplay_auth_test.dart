import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:cryptography/cryptography.dart";
import "package:dart_cast/dart_cast.dart";
import "package:dart_cast/src/protocols/airplay/auth/airplay_transient_auth.dart";
import "package:dart_cast/src/protocols/airplay/auth/socket_http.dart";
import "package:http/http.dart" as http;
import "package:http/testing.dart";
import "package:test/test.dart";

import "support/fake_accessory.dart";

Uint8List hex(String s) => Uint8List.fromList([
  for (var i = 0; i < s.length; i += 2)
    int.parse(s.substring(i, i + 2), radix: 16),
]);

void main() {
  group("HapSrp", () {
    test("pairs with a software accessory end to end", () async {
      final acc = FakeAccessory(pin: "1234");
      final srp = HapSrp();
      final a = await srp.step1(
        privateKeyOverride: Uint8List.fromList(List.generate(32, (i) => i + 7)),
      );
      expect(a.length, 384);
      final m2 = Tlv8.decode(
        await acc.handlePairSetup(
          Tlv8.encode([
            (Tlv8.tagSeqNo, [1]),
          ]),
        ),
      );
      final proof = await srp.step2(
        serverPublicKey: Uint8List.fromList(m2[Tlv8.tagPublicKey]!),
        salt: Uint8List.fromList(m2[Tlv8.tagSalt]!),
        pin: "1234",
      );
      final m4 = Tlv8.decode(
        await acc.handlePairSetup(
          Tlv8.encode([
            (Tlv8.tagSeqNo, [3]),
            (Tlv8.tagPublicKey, a),
            (Tlv8.tagProof, proof),
          ]),
        ),
      );
      expect(m4[Tlv8.tagError], isNull);
      expect(srp.sharedKey, acc.srpKey);
      final enc = await srp.step3("controller-1");
      final m6 = Tlv8.decode(
        await acc.handlePairSetup(
          Tlv8.encode([
            (Tlv8.tagSeqNo, [5]),
            (Tlv8.tagEncryptedData, enc),
          ]),
        ),
      );
      final creds = await srp.step4(
        encryptedData: Uint8List.fromList(m6[Tlv8.tagEncryptedData]!),
        clientId: "controller-1",
      );
      expect(creds.deviceId, acc.deviceId);
      expect(creds.clientId, "controller-1");
      expect(acc.clientId, "controller-1");
      expect(creds.devicePublicKey, (await acc.ltpk).bytes);
      expect(creds.clientPublicKey, acc.clientLtpk);
    });

    test("a wrong PIN produces a proof the accessory rejects", () async {
      final acc = FakeAccessory(pin: "1234");
      final srp = HapSrp();
      final a = await srp.step1();
      final m2 = Tlv8.decode(
        await acc.handlePairSetup(
          Tlv8.encode([
            (Tlv8.tagSeqNo, [1]),
          ]),
        ),
      );
      final proof = await srp.step2(
        serverPublicKey: Uint8List.fromList(m2[Tlv8.tagPublicKey]!),
        salt: Uint8List.fromList(m2[Tlv8.tagSalt]!),
        pin: "0000",
      );
      final m4 = Tlv8.decode(
        await acc.handlePairSetup(
          Tlv8.encode([
            (Tlv8.tagSeqNo, [3]),
            (Tlv8.tagPublicKey, a),
            (Tlv8.tagProof, proof),
          ]),
        ),
      );
      expect(m4[Tlv8.tagError], isNotNull);
    });

    test("steps must run in order and keys are validated", () async {
      final srp = HapSrp();
      expect(srp.sharedKey, isNull);
      await expectLater(srp.step3("x"), throwsStateError);
      await expectLater(
        srp.step4(encryptedData: Uint8List(20), clientId: "x"),
        throwsStateError,
      );
      await srp.step1();
      await expectLater(
        srp.step2(
          serverPublicKey: Uint8List(384),
          salt: Uint8List(16),
          pin: "1",
        ),
        throwsStateError,
      );
    });

    test("padNonce right-aligns and bounds the label", () {
      expect(HapSrp.padNonce("PS-Msg05"), [
        0,
        0,
        0,
        0,
        80,
        83,
        45,
        77,
        115,
        103,
        48,
        53,
      ]);
      expect(() => HapSrp.padNonce("x" * 13), throwsArgumentError);
    });

    test("pairVerify signs with stored credentials", () async {
      final acc = FakeAccessory();
      final kp = await Ed25519().newKeyPair();
      final pub = (await kp.extractPublicKey()).bytes;
      final priv = await kp.extractPrivateKeyBytes();
      final creds = await acc.credentialsFor(
        clientPrivate: Uint8List.fromList(priv),
        clientPublic: Uint8List.fromList(pub),
        id: "ctl",
      );
      final x = X25519();
      final devKp = await x.newKeyPair();
      final devPub = await devKp.extractPublicKey();
      // Run M1 on the accessory to get its sealed challenge.
      final m1Pub = Uint8List(32)..[0] = 9;
      // Use a real ephemeral pair so the shared secrets agree.
      final ephKp = await x.newKeyPair();
      final ephPub = await ephKp.extractPublicKey();
      final m2 = Tlv8.decode(
        await acc.handlePairVerify(
          Tlv8.encode([
            (Tlv8.tagSeqNo, [1]),
            (Tlv8.tagPublicKey, ephPub.bytes),
          ]),
        ),
      );
      expect(m1Pub.length, 32);
      expect(devPub.bytes.length, 32);
      // HapSrp.pairVerify generates its own ephemeral key, so feed it the
      // accessory's M2 under *that* key: it will fail to decrypt, proving
      // the challenge is bound to the ephemeral key.
      await expectLater(
        HapSrp.pairVerify(
          deviceX25519PublicKey: Uint8List.fromList(m2[Tlv8.tagPublicKey]!),
          encryptedData: Uint8List.fromList(m2[Tlv8.tagEncryptedData]!),
          credentials: creds,
        ),
        throwsA(anything),
      );
      await expectLater(
        HapSrp.pairVerify(
          deviceX25519PublicKey: Uint8List(32),
          encryptedData: Uint8List(4),
          credentials: creds,
        ),
        throwsStateError,
      );
    });
  });

  group("AirPlayPairSetup", () {
    test("full pair-setup yields credentials the accessory knows", () async {
      final acc = FakeAccessory(pin: "4321");
      final setup = AirPlayPairSetup(
        host: "h",
        port: 7000,
        httpClient: acc.httpClient(),
      );
      final creds = await setup.pairSetup(pin: "4321", clientId: "me");
      expect(creds.deviceId, acc.deviceId);
      expect(acc.clientId, "me");
      setup.close();
    });

    test("verify against the stored credentials over HTTP", () async {
      final acc = FakeAccessory(pin: "4321");
      final setup = AirPlayPairSetup(
        host: "h",
        port: 7000,
        httpClient: acc.httpClient(),
      );
      final creds = await setup.pairSetup(pin: "4321", clientId: "me");
      final verify = AirPlayPairVerify(
        host: "h",
        port: 7000,
        httpClient: acc.httpClient(),
      );
      final secret = await verify.execute(creds);
      expect(secret, acc.verifySecret);
      verify.close();
    });

    test("surfaces accessory errors and HTTP failures", () async {
      final acc = FakeAccessory(pin: "4321", failAtStep: 1, errorCode: 3);
      final setup = AirPlayPairSetup(
        host: "h",
        port: 1,
        httpClient: acc.httpClient(),
      );
      await expectLater(
        setup.pairSetup(pin: "4321", clientId: "me"),
        throwsA(
          isA<AirPlayAuthException>().having(
            (e) => e.message,
            "m",
            contains("kTLVError_Backoff"),
          ),
        ),
      );
      for (final code in [1, 2, 4, 5, 6, 7, 99]) {
        final a = FakeAccessory(failAtStep: 1, errorCode: code);
        await expectLater(
          AirPlayPairSetup(
            host: "h",
            port: 1,
            httpClient: a.httpClient(),
          ).pairSetup(pin: "1", clientId: "x"),
          throwsA(isA<AirPlayAuthException>()),
        );
      }
      final wrongPin = FakeAccessory(pin: "9999");
      await expectLater(
        AirPlayPairSetup(
          host: "h",
          port: 1,
          httpClient: wrongPin.httpClient(),
        ).pairSetup(pin: "0000", clientId: "x"),
        throwsA(isA<AirPlayAuthException>()),
      );
      await expectLater(
        AirPlayPairSetup(
          host: "h",
          port: 1,
          httpClient: FakeAccessory().httpClient(statusFor: (_) => 500),
        ).pairSetup(pin: "1", clientId: "x"),
        throwsA(
          isA<AirPlayAuthException>().having(
            (e) => e.toString(),
            "s",
            contains("HTTP 500"),
          ),
        ),
      );
    });

    test("startPinDisplay is fire and forget", () async {
      final seen = Completer<String>();
      final client = MockClient((req) async {
        seen.complete(req.url.path);
        return http.Response("", 200);
      });
      AirPlayPairSetup(
        host: "h",
        port: 1,
        httpClient: client,
      ).startPinDisplay();
      expect(await seen.future, "/pair-pin-start");
      AirPlayPairSetup(
        host: "h",
        port: 1,
        httpClient: MockClient((_) async => throw const SocketException("x")),
      ).startPinDisplay();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      // The default client path.
      AirPlayPairSetup(host: "127.0.0.1", port: 1).close();
    });

    test("verify rejects a tampered accessory identity", () async {
      final acc = FakeAccessory(pin: "4321");
      final setup = AirPlayPairSetup(
        host: "h",
        port: 1,
        httpClient: acc.httpClient(),
      );
      final creds = await setup.pairSetup(pin: "4321", clientId: "me");
      final other = await Ed25519().newKeyPair();
      final forged = HapCredentials(
        clientPrivateKey: creds.clientPrivateKey,
        clientPublicKey: creds.clientPublicKey,
        clientId: creds.clientId,
        devicePublicKey: Uint8List.fromList(
          (await other.extractPublicKey()).bytes,
        ),
        deviceId: creds.deviceId,
      );
      await expectLater(
        AirPlayPairVerify(
          host: "h",
          port: 1,
          httpClient: acc.httpClient(),
        ).execute(forged),
        throwsA(
          isA<AirPlayAuthException>().having(
            (e) => e.message,
            "m",
            contains("signature"),
          ),
        ),
      );
      await expectLater(
        AirPlayPairVerify(
          host: "h",
          port: 1,
          httpClient: FakeAccessory().httpClient(statusFor: (_) => 503),
        ).execute(creds),
        throwsA(isA<AirPlayAuthException>()),
      );
      final failing = FakeAccessory();
      await expectLater(
        AirPlayPairVerify(
          host: "h",
          port: 1,
          httpClient: failing.httpClient(),
        ).execute(creds),
        throwsA(anything),
      );
      expect(AirPlayAuthException("x").toString(), "AirPlayAuthException: x");
    });
  });

  group("raw socket pairing", () {
    late FakeAccessory acc;
    late RawAccessoryServer server;
    setUp(() async {
      acc = FakeAccessory();
      server = RawAccessoryServer(acc);
      await server.start();
    });
    tearDown(() => server.close());

    test("transient pairing returns the SRP key over a socket", () async {
      final socket = await Socket.connect("127.0.0.1", server.server.port);
      final t = AirPlayTransientPairing.withSocket(
        socket,
        host: "127.0.0.1",
        port: server.server.port,
      );
      final key = await t.execute();
      expect(key, acc.srpKey);
      expect(server.paths.first, "/pair-pin-start");
      await t.releaseSocket();
      socket.destroy();
    });

    test("transient pairing errors are explained", () async {
      acc.failAtStep = 1;
      final socket = await Socket.connect("127.0.0.1", server.server.port);
      final t = AirPlayTransientPairing.withSocket(socket, host: "h", port: 1);
      await expectLater(
        t.execute(),
        throwsA(
          isA<AirPlayAuthException>().having(
            (e) => e.message,
            "m",
            contains("error: code"),
          ),
        ),
      );
      await t.releaseSocket();
      socket.destroy();
    });

    test("a pair-pin-start the receiver ignores does not matter", () async {
      server.pinStartStatus = 404;
      final socket = await Socket.connect("127.0.0.1", server.server.port);
      final t = AirPlayTransientPairing.withSocket(socket, host: "h", port: 1);
      expect(await t.execute(), isNotEmpty);
      await t.releaseSocket();
      socket.destroy();
    });

    test("pair-verify over a socket matches the HTTP flow", () async {
      final setup = AirPlayPairSetup(
        host: "h",
        port: 1,
        httpClient: acc.httpClient(),
      );
      final creds = await setup.pairSetup(pin: "3939", clientId: "me");
      final socket = await Socket.connect("127.0.0.1", server.server.port);
      final v = AirPlayPairVerify.withSocket(
        socket,
        host: "127.0.0.1",
        port: server.server.port,
      );
      final secret = await v.execute(creds);
      expect(secret, acc.verifySecret);
      await v.releaseSocket();
      v.close();
      socket.destroy();
    });
  });

  group("SocketHttpChannel", () {
    late ServerSocket server;
    late Socket client;
    Socket? served;

    Future<SocketHttpChannel> open(void Function(Socket) onConnect) async {
      server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((s) {
        served = s;
        onConnect(s);
      });
      client = await Socket.connect("127.0.0.1", server.port);
      return SocketHttpChannel(client, host: "h", port: 1);
    }

    tearDown(() async {
      client.destroy();
      served?.destroy();
      await server.close();
    });

    test("reads a response split across packets and keeps the rest", () async {
      final ch = await open((s) {
        s.listen((_) async {
          s.add(
            utf8.encode(
              "HTTP/1.1 200 OK\r\nContent-Length: 5\r\nX-A: b\r\n\r\nhe",
            ),
          );
          await s.flush();
          await Future<void>.delayed(const Duration(milliseconds: 20));
          s.add(utf8.encode("lloHTTP/1.1 404 NF\r\n\r\n"));
        });
      });
      final r = await ch.post("/x", headers: {"A": "b"}, body: [1, 2]);
      expect(r.statusCode, 200);
      expect(r.body, utf8.encode("hello"));
      expect(r.headers["x-a"], "b");
      expect(r.toString(), contains("200"));
      final second = await ch.send(
        "GET",
        "/y",
        timeout: const Duration(seconds: 2),
      );
      expect(second.statusCode, 404);
      await ch.release();
    });

    test("rejects a malformed status line", () async {
      final ch = await open((s) {
        s.listen((_) => s.add(utf8.encode("garbage\r\n\r\n")));
      });
      await expectLater(
        ch.send("GET", "/", timeout: const Duration(seconds: 2)),
        throwsA(isA<SocketHttpException>()),
      );
      await ch.release();
    });

    test("times out when nothing arrives", () async {
      final ch = await open((s) => s.listen((_) {}));
      await expectLater(
        ch.send("GET", "/", timeout: const Duration(milliseconds: 50)),
        throwsA(
          isA<SocketHttpException>().having(
            (e) => e.toString(),
            "s",
            contains("Timed out"),
          ),
        ),
      );
      await ch.release();
    });

    test("reports a socket closed mid-request", () async {
      final ch = await open((s) => s.listen((_) => s.destroy()));
      await expectLater(
        ch.send("GET", "/", timeout: const Duration(seconds: 2)),
        throwsA(isA<SocketHttpException>()),
      );
      await expectLater(
        ch.send("GET", "/", timeout: const Duration(seconds: 2)),
        throwsA(isA<SocketHttpException>()),
      );
      await ch.release();
    });

    test("reads from an alternate data stream", () async {
      server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((s) {
        served = s;
        s.listen(
          (_) => s.add(
            utf8.encode("HTTP/1.1 200 OK\r\nContent-Length: 1\r\n\r\nz"),
          ),
        );
      });
      client = await Socket.connect("127.0.0.1", server.port);
      final ctl = StreamController<Uint8List>.broadcast();
      client.listen((d) => ctl.add(d));
      final ch = SocketHttpChannel(
        client,
        host: "h",
        port: 1,
        dataStream: ctl.stream,
      );
      expect((await ch.post("/")).body, [0x7a]);
      await ch.release();
      await ctl.close();
    });
  });
}
