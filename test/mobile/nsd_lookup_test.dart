import "dart:async";
import "dart:convert";
import "dart:io";

import "package:amped/src/mobile/nsd_lookup.dart";
import "package:dart_cast/dart_cast.dart";
import "package:flutter_test/flutter_test.dart";
import "package:nsd/nsd.dart" as nsd;

nsd.Service _service(String name, List<String> addresses) => nsd.Service(
  name: name,
  type: "_googlecast._tcp",
  port: 8009,
  addresses: [for (final address in addresses) InternetAddress(address)],
  txt: {"fn": utf8.encode("Kitchen"), "fp": null},
);

void main() {
  late nsd.Discovery discovery;
  late List<String> asked;
  late int stopped;

  setUp(() {
    discovery = nsd.Discovery("1");
    asked = [];
    stopped = 0;
  });

  MdnsLookup lookup({Future<nsd.Discovery> Function(String type)? start}) =>
      nsdLookup(
        start:
            start ??
            (type) async {
              asked.add(type);
              return discovery;
            },
        stop: (_) async => stopped++,
        window: const Duration(milliseconds: 20),
      );

  test("a found service is described as dart_cast reads it", () async {
    final found = lookup()("_googlecast._tcp.local").toList();
    await pumpEventQueue();
    discovery.add(_service("one", ["fe80::1", "192.168.1.20"]));

    final info = (await found).single;

    expect(asked, ["_googlecast._tcp"]);
    expect(info.name, "one");
    expect(info.host, "192.168.1.20");
    expect(info.port, 8009);
    expect(info.txtRecords, {"fn": "Kitchen", "fp": ""});
    expect(stopped, 1);
  });

  test("a service there before anyone listens is reported", () async {
    discovery.add(_service("early", ["192.168.1.21"]));

    final found = await lookup()("_fcast._tcp.local").toList();

    expect(found.single.name, "early");
  });

  test("a service without an IPv4 address is skipped", () async {
    final found = lookup()("_googlecast._tcp.local").toList();
    await pumpEventQueue();
    discovery.add(_service("six", ["fe80::1"]));

    expect(await found, isEmpty);
  });

  test("a search that cannot start ends empty", () async {
    final search = lookup(start: (_) async => throw StateError("no Wi-Fi"));

    await expectLater(search("_googlecast._tcp.local"), emitsDone);
  });

  test("cancelled before it started, it is still stopped", () async {
    final started = Completer<nsd.Discovery>();
    final search = lookup(start: (_) => started.future);
    final listening = search("_googlecast._tcp.local").listen((_) {});

    await listening.cancel();
    started.complete(discovery);
    await pumpEventQueue();

    expect(stopped, 1);
  });
}
