import "dart:async";
import "dart:convert";
import "dart:io";

/// A canned upstream response.
class Canned {
  Canned(
    this.body, {
    this.status = 200,
    this.type,
    this.headers = const {},
  });
  final List<int> body;
  final int status;
  final String? type;
  final Map<String, String> headers;
}

/// A loopback HTTP server that answers from a path→response table and
/// records what it was asked.
class UpstreamServer {
  UpstreamServer._(this._server) {
    _server.listen(_handle);
  }

  final HttpServer _server;
  final Map<String, Canned> routes = {};
  final List<HttpRequest> requests = [];
  final List<Map<String, String>> requestHeaders = [];

  static Future<UpstreamServer> start() async =>
      UpstreamServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  String get base => "http://127.0.0.1:${_server.port}";

  void text(String path, String body, {String? type, int status = 200}) {
    routes[path] = Canned(utf8.encode(body), type: type, status: status);
  }

  Future<void> _handle(HttpRequest req) async {
    final h = <String, String>{};
    req.headers.forEach((n, v) => h[n] = v.join(","));
    requests.add(req);
    requestHeaders.add(h);
    final c = routes[req.uri.path];
    if (c == null) {
      req.response.statusCode = 404;
      await req.response.close();
      return;
    }
    req.response.statusCode = c.status;
    if (c.type != null) {
      req.response.headers.set("Content-Type", c.type!);
    }
    c.headers.forEach(req.response.headers.set);
    req.response.add(c.body);
    await req.response.close();
  }

  Future<void> close() => _server.close(force: true);
}

class Fetched {
  Fetched(this.status, this.headers, this.body);
  final int status;
  final HttpHeaders headers;
  final List<int> body;
  String get text => utf8.decode(body);
}

Future<Fetched> fetch(
  String url, {
  String method = "GET",
  Map<String, String> headers = const {},
}) async {
  final client = HttpClient();
  try {
    final req = await client.openUrl(method, Uri.parse(url));
    headers.forEach(req.headers.set);
    final res = await req.close();
    final body = <int>[];
    await for (final c in res) {
      body.addAll(c);
    }
    return Fetched(res.statusCode, res.headers, body);
  } finally {
    client.close(force: true);
  }
}
