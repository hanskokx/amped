import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:cryptography/cryptography.dart";
import "package:dart_cast/dart_cast.dart";

/// A parsed request received by [FakeHapServer].
class HapRequest {
  HapRequest(this.method, this.target, this.protocol, this.headers, this.body);
  final String method;
  final String target;
  final String protocol;
  final Map<String, String> headers;
  final Uint8List body;
}

typedef HapHandler = FutureOr<List<int>> Function(HapRequest request);

/// The accessory half of the HAP encrypted transport: it reads framed
/// ChaCha20-Poly1305 requests with the mirror-image keys and answers with
/// whatever [handler] returns (raw HTTP/RTSP response bytes).
class FakeHapServer {
  FakeHapServer(this.sharedSecret, this.handler, {this.events = false});

  final Uint8List sharedSecret;
  final HapHandler handler;
  final bool events;
  late ServerSocket server;
  final List<HapRequest> requests = [];
  final List<Socket> sockets = [];
  final List<String> received = [];

  int get port => server.port;

  Future<void> start() async {
    final keys =
        events
            ? await deriveEventKeys(sharedSecret)
            : await deriveHapSessionKeys(sharedSecret);
    server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((socket) {
      sockets.add(socket);
      var inCounter = 0;
      var outCounter = 0;
      final buf = BytesBuilder();
      var plain = BytesBuilder();
      socket.listen(
        (data) async {
          buf.add(data);
          while (true) {
            final bytes = buf.toBytes();
            if (bytes.length < 2) return;
            final len = bytes[0] | (bytes[1] << 8);
            if (bytes.length < 2 + len + 16) return;
            final aad = bytes.sublist(0, 2);
            final box = SecretBox(
              bytes.sublist(2, 2 + len),
              nonce: _nonce(inCounter++),
              mac: Mac(bytes.sublist(2 + len, 2 + len + 16)),
            );
            plain.add(
              await Chacha20.poly1305Aead().decrypt(
                box,
                // Server reads what the client wrote with its output key.
                secretKey: SecretKey(keys.outputKey),
                aad: aad,
              ),
            );
            buf.clear();
            buf.add(bytes.sublist(2 + len + 16));
            final req = _tryParse(plain.toBytes());
            if (req == null) continue;
            plain = BytesBuilder();
            requests.add(req.$1);
            plain.add(req.$2);
            final reply = await handler(req.$1);
            final encrypted = await _encrypt(keys.inputKey, outCounter, reply);
            outCounter += (reply.length / 1024).ceil().clamp(1, 1 << 20);
            socket.add(encrypted);
            await socket.flush();
          }
        },
        onError: (_) {},
        onDone: () {},
      );
    });
  }

  /// Pushes unsolicited bytes (an event) to every connected client.
  Future<void> push(List<int> raw) async {
    final keys =
        events
            ? await deriveEventKeys(sharedSecret)
            : await deriveHapSessionKeys(sharedSecret);
    for (final s in sockets) {
      s.add(await _encrypt(keys.inputKey, _pushCounter, raw));
      _pushCounter++;
      await s.flush();
    }
  }

  int _pushCounter = 0;

  static (HapRequest, List<int>)? _tryParse(Uint8List d) {
    for (var i = 0; i + 3 < d.length; i++) {
      if (d[i] == 13 && d[i + 1] == 10 && d[i + 2] == 13 && d[i + 3] == 10) {
        final head = utf8.decode(d.sublist(0, i)).split("\r\n");
        final parts = head.first.split(" ");
        final headers = <String, String>{};
        for (final l in head.skip(1)) {
          final c = l.indexOf(":");
          headers[l.substring(0, c).toLowerCase()] = l.substring(c + 1).trim();
        }
        final cl = int.tryParse(headers["content-length"] ?? "0") ?? 0;
        if (d.length < i + 4 + cl) return null;
        return (
          HapRequest(
            parts[0],
            parts[1],
            parts[2],
            headers,
            Uint8List.fromList(d.sublist(i + 4, i + 4 + cl)),
          ),
          d.sublist(i + 4 + cl),
        );
      }
    }
    return null;
  }

  static Uint8List _nonce(int c) {
    final n = Uint8List(12);
    for (var i = 0; i < 8; i++) {
      n[4 + i] = (c >> (8 * i)) & 0xFF;
    }
    return n;
  }

  Future<Uint8List> _encrypt(Uint8List key, int counter, List<int> data) async {
    final out = BytesBuilder();
    var off = 0;
    var c = counter;
    if (data.isEmpty) return Uint8List(0);
    while (off < data.length) {
      final end = off + 1024 < data.length ? off + 1024 : data.length;
      final chunk = data.sublist(off, end);
      final aad = [chunk.length & 0xFF, chunk.length >> 8];
      final box = await Chacha20.poly1305Aead().encrypt(
        chunk,
        secretKey: SecretKey(key),
        nonce: _nonce(c++),
        aad: aad,
      );
      out
        ..add(aad)
        ..add(box.cipherText)
        ..add(box.mac.bytes);
      off = end;
    }
    return out.toBytes();
  }

  Future<void> close() async {
    for (final s in sockets) {
      s.destroy();
    }
    await server.close();
  }
}

List<int> httpReply(
  int status, {
  String reason = "OK",
  List<int> body = const [],
  Map<String, String> headers = const {},
  String proto = "HTTP/1.1",
  bool contentLength = true,
}) {
  final b = StringBuffer("$proto $status $reason\r\n");
  headers.forEach((k, v) => b.write("$k: $v\r\n"));
  if (contentLength) b.write("Content-Length: ${body.length}\r\n");
  b.write("\r\n");
  return [...utf8.encode(b.toString()), ...body];
}
