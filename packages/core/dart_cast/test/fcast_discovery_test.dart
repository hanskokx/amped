import "dart:async";

import "package:dart_cast/dart_cast.dart";
import "package:test/test.dart";

/// Tests for [FcastDiscoveryProvider] and the FCast mDNS mapping.
///
/// Follows the fake-[MdnsLookup] pattern from discovery_test.dart: the
/// lookup hands back a controller-backed stream the test feeds.
void main() {
  MdnsServiceInfo fcastInfo(
    String instance, {
    Map<String, String>? txt,
    String host = "10.1.1.9",
    int port = 46899,
  }) => MdnsServiceInfo(
    name: "$instance._fcast._tcp.local",
    host: host,
    port: port,
    txtRecords:
        txt ?? {"fp": "bIUK4WTTunmM6Zo0fampYrMDKnnWYzH1DOZlCoJL+nw=", "v": "4"},
  );

  group("toFcastDevice", () {
    test("maps the advertisement onto an FCast device", () {
      final device = fcastInfo("FUTO Receiver").toFcastDevice();
      // No id TXT field on FCast: the instance name stands in.
      expect(device.id, "FUTO Receiver");
      expect(device.name, "FUTO Receiver");
      expect(device.protocol, CastProtocol.fcast);
      expect(device.address.address, "10.1.1.9");
      expect(device.port, 46899);
      expect(device.metadata["fp"], isNotNull);
      expect(device.metadata["v"], "4");
    });

    test("falls back to host:port when the instance name is empty", () {
      // The provider strips the service suffix; a name that is already
      // empty leaves nothing to strip, so host:port stands in.
      const info = MdnsServiceInfo(
        name: "",
        host: "10.1.1.9",
        port: 46899,
        txtRecords: {"fp": "abc", "v": "4"},
      );
      expect(info.toFcastDevice().id, "10.1.1.9:46899");
    });
  });

  group("FcastDiscoveryProvider", () {
    test(
      "queries the fcast service type and emits fingerprinted devices",
      () async {
        final src = StreamController<MdnsServiceInfo>();
        String? asked;
        final provider = FcastDiscoveryProvider(
          mdnsLookup: (type) {
            asked = type;
            return src.stream;
          },
        );
        expect(provider.protocol, CastProtocol.fcast);

        final lists = <List<CastDevice>>[];
        final errors = <Object>[];
        final done = Completer<void>();
        provider
            .startDiscovery(timeout: const Duration(seconds: 5))
            .listen(lists.add, onError: errors.add, onDone: done.complete);
        expect(asked, MdnsDiscovery.fcastServiceType);

        src.add(fcastInfo("One"));
        src.add(fcastInfo("Two"));
        src.add(fcastInfo("One")); // duplicate instance — emitted once
        src.add(fcastInfo("No Fingerprint", txt: {"v": "4"})); // skipped
        src.addError("bad lookup");

        await Future<void>.delayed(const Duration(milliseconds: 50));
        // The provider emits the accumulated list on every new device.
        expect(lists.map((l) => l.map((d) => d.id).toList()), [
          ["One"],
          ["One", "Two"],
        ]);
        expect(errors, ["bad lookup"]);
        await src.close(); // source ends -> stream ends
        await done.future.timeout(const Duration(seconds: 2));
        provider.dispose();
      },
    );

    test("stopDiscovery ends the stream and is repeatable", () async {
      final src = StreamController<MdnsServiceInfo>.broadcast();
      final provider = FcastDiscoveryProvider(mdnsLookup: (_) => src.stream);
      final timedOut =
          provider
              .startDiscovery(timeout: const Duration(milliseconds: 50))
              .toList();
      expect(await timedOut, isEmpty);
      final again =
          provider
              .startDiscovery(timeout: const Duration(seconds: 10))
              .toList();
      provider.stopDiscovery();
      provider.stopDiscovery();
      expect(await again, isEmpty);
      await src.close();
    });

    test("disposing a provider that never started is safe", () {
      // The app disposes providers on teardown regardless of whether a
      // discovery round ever ran.
      FcastDiscoveryProvider().dispose();
    });
  });
}
