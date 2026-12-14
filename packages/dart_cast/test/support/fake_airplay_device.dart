import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:dart_cast/dart_cast.dart";

import "fake_accessory.dart";
import "fake_hap_server.dart";

class PlainRequest {
  PlainRequest(this.method, this.path, this.headers, this.body);
  final String method;
  final String path;
  final Map<String, String> headers;
  final Uint8List body;
}

class PlainReply {
  PlainReply(
    this.status, {
    this.body = const [],
    this.headers = const {},
  });
  final int status;
  final List<int> body;
  final Map<String, String> headers;
}

typedef PlainHandler = FutureOr<PlainReply> Function(PlainRequest r);

/// A loopback AirPlay receiver. It answers plain HTTP (for AirPlay 1 and the
/// /info probe), runs the pairing handshakes against a [FakeAccessory], and
/// then switches the same connection to the HAP encrypted transport.
class FakeAirPlayDevice {
  FakeAirPlayDevice({FakeAccessory? accessory, this.plain, this.encrypted})
    : accessory = accessory ?? FakeAccessory();

  final FakeAccessory accessory;
  PlainHandler? plain;
  HapHandler? encrypted;
  late ServerSocket server;
  final List<PlainRequest> plainRequests = [];
  final List<HapRequest> encryptedRequests = [];
  bool switched = false;
  Uint8List? lastSecret;

  int get port => server.port;

  Future<void> start() async {
    server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    server.listen(_onConnection);
  }

  void _onConnection(Socket socket) {
    final buf = BytesBuilder();
    HapServerConnection? hap;
    var transient = false;
    socket.listen((data) async {
      if (hap != null) {
        hap!.feed(data);
        return;
      }
      buf.add(data);
      while (hap == null) {
        final bytes = buf.toBytes();
        final end = _find(bytes);
        if (end < 0) return;
        final head = utf8.decode(bytes.sublist(0, end)).split("\r\n");
        final parts = head.first.split(" ");
        final headers = <String, String>{};
        for (final l in head.skip(1)) {
          final c = l.indexOf(":");
          headers[l.substring(0, c).toLowerCase()] = l.substring(c + 1).trim();
        }
        final cl = int.tryParse(headers["content-length"] ?? "0") ?? 0;
        if (bytes.length < end + 4 + cl) return;
        final body = Uint8List.fromList(bytes.sublist(end + 4, end + 4 + cl));
        buf.clear();
        buf.add(bytes.sublist(end + 4 + cl));
        final req = PlainRequest(parts[0], parts[1], headers, body);
        plainRequests.add(req);
        PlainReply reply;
        Uint8List? secretAfter;
        if (req.path == "/pair-pin-start") {
          reply = PlainReply(200);
        } else if (req.path == "/pair-setup") {
          final tlv = Tlv8.decode(body);
          final seq = tlv[Tlv8.tagSeqNo]!.first;
          if (seq == 1 && tlv.containsKey(Tlv8.tagFlags)) transient = true;
          final out = await accessory.handlePairSetup(body);
          reply = PlainReply(200, body: out);
          final outTlv = Tlv8.decode(out);
          if (transient && seq == 3 && !outTlv.containsKey(Tlv8.tagError)) {
            secretAfter = accessory.srpKey;
          }
        } else if (req.path == "/pair-verify") {
          final tlv = Tlv8.decode(body);
          final seq = tlv[Tlv8.tagSeqNo]!.first;
          final out = await accessory.handlePairVerify(body);
          reply = PlainReply(200, body: out);
          if (seq == 3 && !Tlv8.decode(out).containsKey(Tlv8.tagError)) {
            secretAfter = accessory.verifySecret;
          }
        } else {
          reply = await (plain?.call(req) ?? PlainReply(404));
        }
        final head2 = StringBuffer("HTTP/1.1 ${reply.status} X\r\n");
        reply.headers.forEach((k, v) => head2.write("$k: $v\r\n"));
        head2.write("Content-Length: ${reply.body.length}\r\n\r\n");
        socket.add(utf8.encode(head2.toString()));
        socket.add(reply.body);
        await socket.flush();
        if (secretAfter != null) {
          switched = true;
          lastSecret = secretAfter;
          final keys = await deriveHapSessionKeys(secretAfter);
          hap = HapServerConnection(
            socket,
            keys,
            (r) => encrypted?.call(r) ?? httpReply(404),
            encryptedRequests,
            initial: buf.toBytes(),
            attach: false,
          );
        }
      }
    }, onError: (_) {});
  }

  static int _find(Uint8List d) {
    for (var i = 0; i + 3 < d.length; i++) {
      if (d[i] == 13 && d[i + 1] == 10 && d[i + 2] == 13 && d[i + 3] == 10) {
        return i;
      }
    }
    return -1;
  }

  Future<void> close() => server.close();
}
