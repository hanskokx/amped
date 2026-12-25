import "dart:async";
import "dart:convert";
import "dart:io";

import "package:amped_logging/amped_logging.dart";
import "package:dart_cast/dart_cast.dart";
import "package:nsd/nsd.dart" as nsd;

/// Finds cast devices with the phone's own service discovery, for
/// `dart_cast`: each search lasts [window].
MdnsLookup nsdLookup({
  Future<nsd.Discovery> Function(String type) start = _start,
  Future<void> Function(nsd.Discovery discovery) stop = nsd.stopDiscovery,
  Duration window = const Duration(seconds: 5),
}) => (serviceType) {
  final found = StreamController<MdnsServiceInfo>();
  nsd.Discovery? discovery;
  Timer? timer;
  var over = false;

  Future<void> stopSearching(nsd.Discovery running) async {
    try {
      await stop(running);
    } on Object catch (error) {
      _log("Could not stop looking for devices", error);
    }
  }

  void finish() {
    if (over) return;
    over = true;
    timer?.cancel();
    final running = discovery;
    if (running != null) unawaited(stopSearching(running));
    unawaited(found.close());
  }

  void report(nsd.Service service, nsd.ServiceStatus status) {
    if (over || status != nsd.ServiceStatus.found) return;
    final info = _info(service);
    if (info != null) found.add(info);
  }

  found
    ..onListen = () async {
      try {
        final running = await start(
          serviceType.replaceFirst(RegExp(r"\.local$"), ""),
        );
        // Nobody waits for it any more: it still has to end.
        if (over) return await stopSearching(running);
        discovery = running..addServiceListener(report);
        for (final service in running.services) {
          report(service, nsd.ServiceStatus.found);
        }
        timer = Timer(window, finish);
      } on Object catch (error) {
        _log("Could not look for devices", error);
        finish();
      }
    }
    ..onCancel = finish;
  return found.stream;
};

Future<nsd.Discovery> _start(String type) =>
    nsd.startDiscovery(type, ipLookupType: nsd.IpLookupType.any);

/// [service] as `dart_cast` reads it, or null without the name, port or IPv4
/// address a device is reached by.
MdnsServiceInfo? _info(nsd.Service service) {
  final name = service.name;
  final port = service.port;
  final address = service.addresses
      ?.where((address) => address.type == InternetAddressType.IPv4)
      .firstOrNull;
  if (name == null || port == null || address == null) return null;
  return MdnsServiceInfo(
    name: name,
    host: address.address,
    port: port,
    txtRecords: {
      for (final MapEntry(:key, :value) in (service.txt ?? const {}).entries)
        key: value == null ? "" : utf8.decode(value, allowMalformed: true),
    },
  );
}

void _log(String message, Object error) => Arcane.log(
  message,
  level: Level.warning,
  module: "NsdLookup",
  metadata: {"error": "$error"},
);
