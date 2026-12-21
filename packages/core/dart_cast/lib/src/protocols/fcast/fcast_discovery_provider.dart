import "dart:async";

import "../../core/cast_device.dart";
import "../../core/discovery_provider.dart";
import "../../utils/logger.dart";
import "../../utils/mdns_discovery.dart";

/// Discovers FCast receivers via mDNS (_fcast._tcp.local).
///
/// Queries the local network for FCast services, parses TXT records via
/// [MdnsServiceInfo], and emits [CastDevice] lists as devices are found.
/// Only receivers advertising an SPKI fingerprint (the `fp` TXT key) are
/// emitted — without it the session cannot pin the receiver's TLS
/// certificate and could never complete the v4 handshake.
class FcastDiscoveryProvider implements DeviceDiscoveryProvider {
  final MdnsLookup _mdnsLookup;
  StreamController<List<CastDevice>>? _controller;
  StreamSubscription<MdnsServiceInfo>? _subscription;
  final Map<String, CastDevice> _devices = {};

  /// Creates an [FcastDiscoveryProvider].
  ///
  /// An optional [mdnsLookup] can be provided for testing.
  FcastDiscoveryProvider({MdnsLookup? mdnsLookup})
    : _mdnsLookup = mdnsLookup ?? _defaultMdnsLookup;

  @override
  CastProtocol get protocol => CastProtocol.fcast;

  @override
  Stream<List<CastDevice>> startDiscovery({
    Duration timeout = const Duration(seconds: 10),
  }) {
    stopDiscovery();
    _devices.clear();
    _controller = StreamController<List<CastDevice>>();

    CastLogger.info("FCast: starting mDNS discovery");
    final stream = _mdnsLookup(MdnsDiscovery.fcastServiceType);
    _subscription = stream.listen(
      (info) {
        if (!info.txtRecords.containsKey("fp")) {
          CastLogger.debug(
            'FCast: skipping "${info.name}" — no fingerprint in TXT '
            "records, cannot pin its certificate",
          );
          return;
        }
        final device = info.toFcastDevice();
        if (!_devices.containsKey(device.id)) {
          CastLogger.info(
            'FCast: found "${device.name}" at ${device.address.address}:${device.port}',
          );
          _devices[device.id] = device;
          if (_controller?.isClosed == false) {
            _controller!.add(_devices.values.toList());
          }
        }
      },
      onError: (Object error) {
        CastLogger.error("FCast: discovery error: $error");
        if (_controller?.isClosed == false) {
          _controller!.addError(error);
        }
      },
      onDone: () {
        if (_controller?.isClosed == false) {
          _controller!.close();
        }
      },
    );

    // Close after timeout
    Timer(timeout, () {
      stopDiscovery();
    });

    return _controller!.stream;
  }

  @override
  void stopDiscovery() {
    _subscription?.cancel();
    _subscription = null;
    if (_controller?.isClosed == false) {
      _controller?.close();
    }
    _controller = null;
  }

  @override
  void dispose() {
    stopDiscovery();
  }

  /// Default mDNS lookup using the multicast_dns package.
  static Stream<MdnsServiceInfo> _defaultMdnsLookup(String serviceType) {
    return MdnsDiscovery.discover(serviceType);
  }
}
