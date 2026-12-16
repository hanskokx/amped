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

/// One encrypted connection on the accessory side. Reads framed requests
/// with the mirror-image keys and answers with whatever [handler] returns.
class HapServerConnection {
  HapServerConnection(
    this.socket,
    this.keys,
    this.handler,
    this.requests, {
    List<int> initial = const [],
    bool attach = true,
  }) {
    if (initial.isNotEmpty) feed(initial);
    if (attach) {
      socket.listen((data) => feed(data), onError: (_) {}, onDone: () {});
    }
  }

  /// Hands raw bytes from the socket to this connection.
  void feed(List<int> data) {
    _buf.add(data);
    _drain();
  }

  final Socket socket;
  final ({Uint8List outputKey, Uint8List inputKey}) keys;
  final HapHandler handler;
  final List<HapRequest> requests;
  final BytesBuilder _buf = BytesBuilder();
  BytesBuilder _plain = BytesBuilder();
  int _in = 0;
  int _out = 0;
  Future<void> _chain = Future.value();

  void _drain() {
    _chain = _chain.then((_) => _process());
  }

  Future<void> _process() async {
    while (true) {
      final bytes = _buf.toBytes();
      if (bytes.length < 2) return;
      final len = bytes[0] | (bytes[1] << 8);
      if (bytes.length < 2 + len + 16) return;
      final box = SecretBox(
        bytes.sublist(2, 2 + len),
        nonce: FakeHapServer._nonce(_in++),
        mac: Mac(bytes.sublist(2 + len, 2 + len + 16)),
      );
      _plain.add(
        await Chacha20.poly1305Aead().decrypt(
          box,
          secretKey: SecretKey(keys.outputKey),
          aad: bytes.sublist(0, 2),
        ),
      );
      _buf.clear();
      _buf.add(bytes.sublist(2 + len + 16));
      final req = FakeHapServer._tryParse(_plain.toBytes());
      if (req == null) continue;
      _plain = BytesBuilder();
      _plain.add(req.$2);
      requests.add(req.$1);
      final reply = await handler(req.$1);
      socket.add(await encrypt(reply));
      await socket.flush();
    }
  }

  Future<Uint8List> encrypt(List<int> data) async {
    final out = BytesBuilder();
    var off = 0;
    while (off < data.length) {
      final end = off + 1024 < data.length ? off + 1024 : data.length;
      final chunk = data.sublist(off, end);
      final aad = [chunk.length & 0xFF, chunk.length >> 8];
      final box = await Chacha20.poly1305Aead().encrypt(
        chunk,
        secretKey: SecretKey(keys.inputKey),
        nonce: FakeHapServer._nonce(_out++),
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

  Future<void> push(List<int> raw) async {
    socket.add(await encrypt(raw));
    await socket.flush();
  }
}

/// The accessory half of the HAP encrypted transport.
class FakeHapServer {
  FakeHapServer(this.sharedSecret, this.handler, {this.events = false});

  final Uint8List sharedSecret;
  final HapHandler handler;
  final bool events;
  late ServerSocket server;
  final List<HapRequest> requests = [];
  final List<Socket> sockets = [];
  final List<HapServerConnection> connections = [];

  int get port => server.port;

  Future<void> start() async {
    final keys =
        events
            ? await deriveEventKeys(sharedSecret)
            : await deriveHapSessionKeys(sharedSecret);
    server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((socket) {
      sockets.add(socket);
      connections.add(HapServerConnection(socket, keys, handler, requests));
    });
  }

  /// Pushes unsolicited bytes (an event) to every connected client.
  Future<void> push(List<int> raw) async {
    for (final c in connections) {
      await c.push(raw);
    }
  }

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
