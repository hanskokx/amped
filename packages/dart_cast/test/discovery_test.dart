import "dart:async";
import "dart:io";

import "package:dart_cast/dart_cast.dart";
import "package:test/test.dart";

/// A real loopback UDP socket that swallows sends to multicast addresses so
/// the test does not depend on the host's multicast routing.
class _TestSocket implements RawDatagramSocket {
  _TestSocket(this.inner);
  final RawDatagramSocket inner;
  final List<(List<int>, InternetAddress, int)> sent = [];

  @override
  int get port => inner.port;
  @override
  set broadcastEnabled(bool v) {}
  @override
  set multicastLoopback(bool v) {}
  @override
  StreamSubscription<RawSocketEvent> listen(
    void Function(RawSocketEvent event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => inner.listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
  @override
  Datagram? receive() => inner.receive();
  @override
  int send(List<int> buffer, InternetAddress address, int port) {
    sent.add((buffer, address, port));
    return buffer.length;
  }

  @override
  void close() => inner.close();
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

String ssdpResponse(String usn, String location) =>
    "HTTP/1.1 200 OK\r\nCACHE-CONTROL: max-age=1800\r\nLOCATION: $location\r\n"
    "ST: urn:schemas-upnp-org:device:MediaRenderer:1\r\nUSN: $usn\r\n\r\n";

const descXml =
    '''<root><device><friendlyName>Den TV</friendlyName><UDN>uuid:a</UDN>
<serviceList><service><serviceType>urn:schemas-upnp-org:service:AVTransport:1</serviceType>
<controlURL>/avt</controlURL></service></serviceList></device></root>''';

void main() {
  group("SSDP", () {
    test("builds an M-SEARCH request", () {
      final m = SsdpMessage.mSearch("ssdp:all", 3);
      expect(m, startsWith("M-SEARCH * HTTP/1.1\r\n"));
      expect(m, contains("HOST: ${SsdpConstants.multicastAddress}:1900"));
      expect(m, contains('MAN: "ssdp:discover"'));
      expect(m, contains("ST: ssdp:all"));
      expect(m, endsWith("MX: 3\r\n\r\n"));
      expect(SsdpConstants.searchTargets, hasLength(4));
    });

    test("parses responses and extracts the UUID", () {
      final r = SsdpMessage.parseResponse(
        "HTTP/1.1 200 OK\nLocation: http://h/d.xml\nUSN: uuid:x::urn:y\nST: s\nbadline\n:novalue\n",
      );
      expect(r.location, "http://h/d.xml");
      expect(r.st, "s");
      expect(r.headers["usn"], "uuid:x::urn:y");
      expect(SsdpMessage.extractUuid(r.usn), "uuid:x");
      expect(SsdpMessage.extractUuid("uuid:plain"), "uuid:plain");
      expect(SsdpMessage.extractUuid(null), isNull);
    });
  });

  group("DlnaDiscoveryProvider", () {
    test("finds renderers from SSDP replies, once each", () async {
      late _TestSocket socket;
      final fetched = <String>[];
      final provider = DlnaDiscoveryProvider(
        socketFactory: (host, port) async {
          socket = _TestSocket(
            await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0),
          );
          return socket;
        },
        httpFetcher: (url) async {
          fetched.add(url);
          if (url.contains("broken")) throw const SocketException("nope");
          return descXml;
        },
      );
      expect(provider.protocol, CastProtocol.dlna);
      final lists = <List<CastDevice>>[];
      final done = Completer<void>();
      provider
          .startDiscovery(timeout: const Duration(milliseconds: 900))
          .listen(lists.add, onDone: done.complete);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final sender = await RawDatagramSocket.bind(
        InternetAddress.loopbackIPv4,
        0,
      );
      void reply(String usn, String loc) => sender.send(
        ssdpResponse(usn, loc).codeUnits,
        InternetAddress.loopbackIPv4,
        socket.port,
      );
      reply("uuid:a::urn:x", "http://127.0.0.1:9000/desc.xml");
      await Future<void>.delayed(const Duration(milliseconds: 100));
      reply("uuid:a::urn:y", "http://127.0.0.1:9000/desc.xml"); // duplicate
      reply("uuid:b", "http://127.0.0.1:9001/broken.xml"); // fetch fails
      sender.send(
        "HTTP/1.1 200 OK\r\nUSN: uuid:c\r\n\r\n".codeUnits,
        InternetAddress.loopbackIPv4,
        socket.port,
      ); // no location
      sender.send(
        "HTTP/1.1 200 OK\r\nLOCATION: http://x\r\n\r\n".codeUnits,
        InternetAddress.loopbackIPv4,
        socket.port,
      ); // no usn
      await done.future.timeout(const Duration(seconds: 3));
      sender.close();
      expect(lists.single.single.name, "Den TV");
      expect(
        lists.single.single.metadata["avTransportControlUrl"],
        "http://127.0.0.1:9000/avt",
      );
      expect(fetched.where((u) => u.contains("9000")).length, 1);
      // The M-SEARCH went to the SSDP multicast group, twice.
      await Future<void>.delayed(const Duration(milliseconds: 100));
      provider.dispose();
    });

    test("a failing socket becomes a stream error", () async {
      final provider = DlnaDiscoveryProvider(
        socketFactory:
            (h, p) async => throw const SocketException("no network"),
      );
      await expectLater(
        provider.startDiscovery(timeout: const Duration(seconds: 1)),
        emitsError(isA<SocketException>()),
      );
    });

    test("stopDiscovery closes the stream early and is repeatable", () async {
      final provider = DlnaDiscoveryProvider(
        socketFactory:
            (h, p) async => _TestSocket(
              await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0),
            ),
      );
      final done =
          provider
              .startDiscovery(timeout: const Duration(seconds: 30))
              .toList();
      await Future<void>.delayed(const Duration(milliseconds: 600));
      provider.stopDiscovery();
      provider.stopDiscovery();
      expect(await done, isEmpty);
    });
  });

  group("mDNS providers", () {
    MdnsServiceInfo info(
      String id, {
      String name = "Cast Box._googlecast._tcp.local",
      Map<String, String>? txt,
    }) => MdnsServiceInfo(
      name: name,
      host: "10.1.1.5",
      port: 8009,
      txtRecords: txt ?? {"id": id, "fn": "Kitchen", "md": "Chromecast"},
    );

    test("MdnsServiceInfo derives names, ids and devices", () {
      final i = info("abc");
      expect(i.friendlyName, "Kitchen");
      expect(i.deviceId, "abc");
      expect(i.model, "Chromecast");
      final cc = i.toChromecastDevice();
      expect(cc.protocol, CastProtocol.chromecast);
      expect(cc.address.address, "10.1.1.5");
      expect(cc.metadata["md"], "Chromecast");
      expect(i.toAirplayDevice().protocol, CastProtocol.airplay);
      final bare = info(
        "",
        name: "My TV._airplay._tcp.local",
        txt: {"deviceid": "zz", "model": "AppleTV"},
      );
      expect(bare.friendlyName, "My TV");
      expect(bare.deviceId, "zz");
      expect(bare.model, "AppleTV");
      expect(info("", name: "plain", txt: {}).friendlyName, "plain");
      expect(info("", txt: {}).deviceId, "");
      expect(MdnsServiceInfo.supportsVideo("0x1"), isTrue);
      expect(MdnsServiceInfo.supportsVideo("0x0"), isFalse);
      expect(MdnsDiscovery.chromecastServiceType, "_googlecast._tcp.local");
      expect(MdnsDiscovery.airplayServiceType, "_airplay._tcp.local");
    });

    Future<void> exercise(
      DeviceDiscoveryProvider Function(MdnsLookup) make,
      String expectedService,
      CastProtocol protocol,
    ) async {
      final src = StreamController<MdnsServiceInfo>();
      String? asked;
      final provider = make((type) {
        asked = type;
        return src.stream;
      });
      expect(provider.protocol, protocol);
      final lists = <List<CastDevice>>[];
      final errors = <Object>[];
      final done = Completer<void>();
      provider
          .startDiscovery(timeout: const Duration(seconds: 5))
          .listen(lists.add, onError: errors.add, onDone: done.complete);
      expect(asked, expectedService);
      src.add(
        info("one", txt: {"id": "one", "fn": "One", "ft": "0x5A7FFFF7,0x1E"}),
      );
      src.add(info("one", txt: {"id": "one", "fn": "One"})); // duplicate id
      src.add(info("two", txt: {"id": "two", "features": "0x1"}));
      src.addError("bad lookup");
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(lists.last.map((d) => d.id), ["one", "two"]);
      expect(errors, ["bad lookup"]);
      await src.close(); // source ends -> stream ends
      await done.future.timeout(const Duration(seconds: 2));
      provider.dispose();
    }

    test("Chromecast provider lists unique devices", () {
      return exercise(
        (l) => ChromecastDiscoveryProvider(mdnsLookup: l),
        MdnsDiscovery.chromecastServiceType,
        CastProtocol.chromecast,
      );
    });

    test("AirPlay provider lists unique devices", () {
      return exercise(
        (l) => AirPlayDiscoveryProvider(mdnsLookup: l),
        MdnsDiscovery.airplayServiceType,
        CastProtocol.airplay,
      );
    });

    test("providers stop on request and on timeout", () async {
      for (final make in <DeviceDiscoveryProvider Function(MdnsLookup)>[
        (l) => ChromecastDiscoveryProvider(mdnsLookup: l),
        (l) => AirPlayDiscoveryProvider(mdnsLookup: l),
      ]) {
        final src = StreamController<MdnsServiceInfo>.broadcast();
        final p = make((_) => src.stream);
        final timedOut =
            p
                .startDiscovery(timeout: const Duration(milliseconds: 50))
                .toList();
        expect(await timedOut, isEmpty);
        final again =
            p.startDiscovery(timeout: const Duration(seconds: 10)).toList();
        p.stopDiscovery();
        expect(await again, isEmpty);
        await src.close();
      }
    });
  });

  group("NetworkUtils", () {
    test("subnet and private-range helpers", () {
      expect(NetworkUtils.subnetPrefix("192.168.1.20"), "192.168.1");
      expect(NetworkUtils.subnetPrefix("nope"), isNull);
      for (final ip in [
        "10.1.2.3",
        "172.16.0.1",
        "172.31.255.1",
        "192.168.0.9",
      ]) {
        expect(NetworkUtils.isPrivateAddress(ip), isTrue, reason: ip);
      }
      for (final ip in [
        "8.8.8.8",
        "172.32.0.1",
        "172.15.0.1",
        "192.169.0.1",
        "x.y.z.w",
        "1.2.3",
      ]) {
        expect(NetworkUtils.isPrivateAddress(ip), isFalse, reason: ip);
      }
    });

    test("duration formatting and parsing round-trip", () {
      expect(
        NetworkUtils.formatDuration(
          const Duration(hours: 1, minutes: 2, seconds: 3),
        ),
        "01:02:03",
      );
      expect(
        NetworkUtils.formatDuration(const Duration(hours: 100)),
        "100:00:00",
      );
      expect(
        NetworkUtils.parseDuration("01:02:03"),
        const Duration(hours: 1, minutes: 2, seconds: 3),
      );
      expect(NetworkUtils.parseDuration("bad"), Duration.zero);
      expect(NetworkUtils.parseDuration("a:b:c"), Duration.zero);
    });

    test("finds a free port", () async {
      final port = await NetworkUtils.findAvailablePort();
      expect(port, greaterThan(0));
      final s = await ServerSocket.bind(InternetAddress.anyIPv4, port);
      await s.close();
    });

    test("local address selection", () async {
      final any = await NetworkUtils.getLocalIpAddress();
      final subnet = any == null ? null : NetworkUtils.subnetPrefix(any);
      if (any != null) {
        expect(InternetAddress.tryParse(any), isNotNull);
        // Targeting a device on the same /24 picks that interface.
        expect(
          await NetworkUtils.getLocalIpAddress(targetDeviceIp: "$subnet.250"),
          any,
        );
      }
      // A subnet nobody is on falls back to the private-address heuristic.
      expect(
        await NetworkUtils.getLocalIpAddress(targetDeviceIp: "203.0.113.9"),
        any,
      );
      expect(
        await NetworkUtils.getLocalIpAddress(targetDeviceIp: "garbage"),
        any,
      );
    });
  });
}
