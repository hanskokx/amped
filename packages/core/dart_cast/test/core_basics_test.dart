import "dart:async";
import "dart:io";

import "package:dart_cast/dart_cast.dart";
import "package:test/test.dart";

class _FakeProvider implements DeviceDiscoveryProvider {
  _FakeProvider(this.protocol);
  @override
  final CastProtocol protocol;
  final StreamController<List<CastDevice>> controller =
      StreamController<List<CastDevice>>();
  bool stopped = false;
  bool disposed = false;

  @override
  Stream<List<CastDevice>> startDiscovery({
    Duration timeout = const Duration(seconds: 10),
  }) => controller.stream;

  @override
  void stopDiscovery() => stopped = true;

  @override
  void dispose() {
    disposed = true;
    controller.close();
  }
}

class _FakeSession extends CastSession {
  _FakeSession(super.device);
  bool disconnected = false;
  bool failDisconnect = false;

  @override
  Future<void> loadMedia(CastMedia media) async {}
  @override
  Future<void> play() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> seek(Duration position) async {}
  @override
  Future<void> setVolume(double volume) async {}
  @override
  Future<void> setSubtitle(CastSubtitle? subtitle) async {}
  @override
  Future<void> disconnect() async {
    disconnected = true;
    if (failDisconnect) throw StateError("boom");
  }
}

CastDevice _dev(
  String id, {
  CastProtocol protocol = CastProtocol.dlna,
  String ip = "10.0.0.5",
  Map<String, String> metadata = const {},
}) => CastDevice(
  id: id,
  name: "Dev $id",
  protocol: protocol,
  address: InternetAddress(ip),
  port: 80,
  metadata: metadata,
);

void main() {
  group("CastDevice", () {
    test("round-trips through JSON", () {
      final d = _dev("a", metadata: {"k": "v"});
      final back = CastDevice.fromJson(d.toJson());
      expect(back, d);
      expect(back.metadata, {"k": "v"});
      expect(back.address.address, "10.0.0.5");
      expect(back.hashCode, d.hashCode);
      expect(d.toString(), contains("10.0.0.5:80"));
    });

    test("fromJson tolerates missing metadata and stringifies values", () {
      final d = CastDevice.fromJson({
        "id": "x",
        "name": "n",
        "protocol": "airplay",
        "address": "1.2.3.4",
        "port": 7000,
      });
      expect(d.metadata, isEmpty);
      final e = CastDevice.fromJson({
        "id": "x",
        "name": "n",
        "protocol": "chromecast",
        "address": "1.2.3.4",
        "port": 7000,
        "metadata": {"n": 5},
      });
      expect(e.metadata["n"], "5");
    });

    test("equality is by id", () {
      expect(_dev("a") == _dev("a", ip: "10.0.0.9"), isTrue);
      expect(_dev("a") == _dev("b"), isFalse);
    });
  });

  group("exceptions", () {
    test("toString includes cause when present", () {
      expect(CastException("m").toString(), "CastException: m");
      expect(CastException("m", "c").toString(), contains("cause: c"));
    });

    test("subclasses carry data", () {
      expect(NeedsPairingException().message, contains("PIN"));
      expect(PlaybackException("p", statusCode: 3).statusCode, 3);
      final p = ProtocolException("bad", CastProtocol.dlna);
      expect(p.toString(), "ProtocolException(dlna): bad");
      expect(DeviceUnreachableException("x"), isA<CastException>());
      expect(ConnectionLostException("x"), isA<CastException>());
      expect(MediaLoadFailedException("x"), isA<CastException>());
      expect(ProxyUpstreamException("x"), isA<CastException>());
      expect(DiscoveryException("x"), isA<CastException>());
      expect(UnsupportedFeatureException("x"), isA<CastException>());
    });
  });

  group("SessionStateMachine", () {
    test("follows the valid lifecycle and emits states", () async {
      final m = SessionStateMachine();
      final seen = <SessionState>[];
      m.stateStream.listen(seen.add);
      m.transitionTo(SessionState.connecting);
      m.transitionTo(SessionState.connecting); // no-op
      m.transitionTo(SessionState.connected);
      m.transitionTo(SessionState.loading);
      m.transitionTo(SessionState.playing);
      await Future<void>.delayed(Duration.zero);
      expect(seen, [
        SessionState.connecting,
        SessionState.connected,
        SessionState.loading,
        SessionState.playing,
      ]);
      expect(m.canTransitionTo(SessionState.connecting), isFalse);
      expect(m.canTransitionTo(SessionState.disconnected), isTrue);
      expect(
        () => m.transitionTo(SessionState.connected),
        throwsA(isA<StateError>()),
      );
      m.forceState(SessionState.idle);
      expect(m.state, SessionState.idle);
      m.dispose();
    });
  });

  group("CastSession", () {
    test("tracks position, duration, volume and connects", () async {
      final s = _FakeSession(_dev("a"));
      await s.connect();
      expect(s.state, SessionState.connected);
      final pos = s.positionStream.first;
      final dur = s.durationStream.first;
      final vol = s.volumeStream.first;
      final st = s.stateStream.first;
      expect(s.volume, isNull);
      s.updatePosition(const Duration(seconds: 3));
      s.updateDuration(const Duration(seconds: 9));
      s.updateVolume(.5);
      s.stateMachine.transitionTo(SessionState.loading);
      expect(await pos, const Duration(seconds: 3));
      expect(await dur, const Duration(seconds: 9));
      expect(await vol, .5);
      expect(s.volume, .5);
      expect(await st, SessionState.loading);
      expect(s.position, const Duration(seconds: 3));
      expect(s.duration, const Duration(seconds: 9));
      s.dispose();
    });
  });

  group("CastService", () {
    test("connect, reconnect, replace and dispose sessions", () async {
      final made = <_FakeSession>[];
      final service = CastService(
        sessionFactory: (d) {
          final s = _FakeSession(d);
          made.add(s);
          return s;
        },
      );
      expect(await service.reconnect(), isNull);
      final first = await service.connect(_dev("a"));
      expect(service.activeSession, first);
      expect(service.lastDevice, _dev("a"));
      made.first.failDisconnect = true;
      await service.connect(_dev("b")); // disconnect error is swallowed
      expect(made.first.disconnected, isTrue);
      expect(service.lastDevice, _dev("b"));
      service.setLastDevice(_dev("c"));
      final re = await service.reconnect();
      expect(re!.device, _dev("c"));
      made[1].failDisconnect = true;
      await service.dispose();
      expect(service.activeSession, isNull);
    });

    test("connect without a factory throws", () {
      expect(
        () => CastService().connect(_dev("a")),
        throwsA(isA<StateError>()),
      );
    });

    test("discovery delegates to the manager", () async {
      final p = _FakeProvider(CastProtocol.dlna);
      final service = CastService(discoveryProviders: [p]);
      final stream = service.startDiscovery();
      final got = stream.first;
      p.controller.add([_dev("a")]);
      expect((await got).single.id, "a");
      service.stopDiscovery();
      expect(p.stopped, isTrue);
      await service.dispose();
      expect(p.disposed, isTrue);
    });
  });

  group("DiscoveryManager", () {
    test("merges, dedupes and filters computers", () async {
      final dlna = _FakeProvider(CastProtocol.dlna);
      final air = _FakeProvider(CastProtocol.airplay);
      final m = DiscoveryManager([dlna, air]);
      final out = <List<CastDevice>>[];
      m.startDiscovery(timeout: const Duration(seconds: 5)).listen(out.add);
      dlna.controller.add([_dev("a"), _dev("a")]);
      air.controller.add([
        _dev("a"),
        _dev(
          "mac",
          protocol: CastProtocol.airplay,
          metadata: {"model": "MacBookPro"},
        ),
        _dev(
          "tv",
          protocol: CastProtocol.airplay,
          metadata: {"model": "AppleTV"},
        ),
      ]);
      dlna.controller.addError("oops");
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(out.last.map((d) => d.id), ["a", "tv"]);
      await dlna.controller.close();
      m.dispose();
      expect(air.stopped, isTrue);
      expect(dlna.disposed, isTrue);
    });

    test("protocol filter and empty match closes the stream", () async {
      final dlna = _FakeProvider(CastProtocol.dlna);
      final m = DiscoveryManager([dlna]);
      final done =
          m.startDiscovery(protocols: {CastProtocol.chromecast}).toList();
      expect(await done, isEmpty);
      m.dispose();
    });

    test("stream closes on timeout", () async {
      final dlna = _FakeProvider(CastProtocol.dlna);
      final m = DiscoveryManager([dlna]);
      final done =
          m.startDiscovery(timeout: const Duration(milliseconds: 30)).toList();
      expect(await done, isEmpty);
      expect(dlna.stopped, isTrue);
    });
  });
}
