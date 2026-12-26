import "dart:async";
import "dart:io";

import "package:dart_cast/dart_cast.dart";

/// A discovery provider that reports [devices] and then ends.
class FakeDiscovery implements DeviceDiscoveryProvider {
  FakeDiscovery(this.devices);

  final List<CastDevice> devices;
  int scans = 0;

  @override
  CastProtocol get protocol => CastProtocol.chromecast;

  @override
  Stream<List<CastDevice>> startDiscovery({
    Duration timeout = const Duration(seconds: 5),
  }) {
    scans++;
    return Stream.value(devices);
  }

  @override
  void stopDiscovery() {}

  @override
  void dispose() {}
}

CastDevice device(
  String id,
  String name, {
  CastProtocol protocol = CastProtocol.chromecast,
  Map<String, String> metadata = const {},
}) => CastDevice(
  id: id,
  name: name,
  protocol: protocol,
  address: InternetAddress.loopbackIPv4,
  port: 8009,
  metadata: metadata,
);
