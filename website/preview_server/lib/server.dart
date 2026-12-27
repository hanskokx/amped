import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:amped_preset/amped_preset.dart";

import "picture.dart";

/// Where the site is, for the addresses in a card, which must be whole. Not
/// taken from the request, which could name anywhere.
const String _origin = "https://www.amped-player.com";

/// Answers `/s`, the studio's [page] with the card of the preset its link
/// carries, and `/s.webp`, that preset's picture.
Future<HttpServer> serve({required String page, required Painter painter, required int port}) async {
  final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
  server.listen((request) => unawaited(_answer(request, page, painter)));
  return server;
}

Future<void> _answer(HttpRequest request, String page, Painter painter) async {
  final response = request.response;
  try {
    final path = request.uri.path;
    final head = request.method == "HEAD";
    if (path != "/s" && path != "/s.webp") {
      response.statusCode = HttpStatus.notFound;
    } else if (!head && request.method != "GET") {
      response.statusCode = HttpStatus.methodNotAllowed;
    } else {
      final (payload, shared) = await _shared(request.uri);
      if (path == "/s") {
        final body = utf8.encode(cardPage(page, shared: shared, payload: payload));
        response.headers
          ..contentType = ContentType.html
          ..set(HttpHeaders.cacheControlHeader, "public, max-age=300");
        if (!head) response.add(body);
      } else {
        // A HEAD only asks whether there is a picture, so none is drawn.
        final picture = shared == null || head ? null : await _paint(painter, shared);
        if (shared != null && (head || picture != null)) {
          response.headers
            ..contentType = ContentType("image", "webp")
            ..set(HttpHeaders.cacheControlHeader, "public, max-age=86400");
          if (picture != null) response.add(picture);
        } else {
          response
            ..statusCode = HttpStatus.found
            ..headers.set(HttpHeaders.locationHeader, "/images/amped-square.png");
        }
      }
    }
    await response.close();
  } on IOException {
    // The one asking went away.
  } on Object catch (error, stack) {
    // Nothing above should get here, and if it does the other requests in
    // flight must not go down with this one.
    stderr.writeln("$error\n$stack");
    unawaited(response.close().catchError((_) {}));
  }
}

Future<Uint8List?> _paint(Painter painter, SharedPreset shared) async {
  try {
    return await painter.paint(shared);
  } on Object catch (error, stack) {
    stderr.writeln("$error\n$stack");
    return null;
  }
}

/// The preset [uri] carries and how it is written there, or nulls when it
/// carries none that can be read.
Future<(String?, SharedPreset?)> _shared(Uri uri) async {
  try {
    final payload = uri.queryParameters["p"];
    if (payload == null) return (null, null);
    final shared = await ShareLink.read("p=$payload", (bytes) => gzip.decoder.bind(Stream.value(bytes)));
    return (payload, shared);
  } on Object {
    // A link cut short, or a query that is not valid percent-encoding.
    return (null, null);
  }
}

/// [page] with the card of [shared], whose link wrote it as [payload]. A
/// preset that can't be read leaves the page as it is.
String cardPage(String page, {SharedPreset? shared, String? payload}) {
  if (shared == null || payload == null) return page;
  final Preset preset;
  try {
    preset = Preset.parse(shared.source);
  } on Object {
    return page;
  }

  const escape = HtmlEscape();
  final author = preset.author;
  final title = escape.convert(author == null || author.isEmpty ? preset.name : "${preset.name} by $author");
  final own = preset.description;
  final description = own == null || own.isEmpty
      // The page's, which is HTML already.
      ? RegExp('<meta name="description" content="([^"]*)"').firstMatch(page)?.group(1) ?? ""
      : escape.convert(own);
  final image = "$_origin/s.webp?p=${Uri.encodeQueryComponent(payload)}";

  final tags = <(String, String, String)>[
    ("name", "description", description),
    ("property", "og:title", title),
    ("property", "og:description", description),
    ("property", "og:image", image),
    ("property", "og:image:width", "$pictureWidth"),
    ("property", "og:image:height", "$pictureHeight"),
    ("property", "og:image:alt", title),
    ("name", "twitter:card", "summary_large_image"),
  ];
  var result = page.replaceFirst(RegExp(r"<title>[^<]*</title>"), "<title>$title</title>");
  for (final (attribute, key, _) in tags) {
    result = result.replaceAll(RegExp('<meta $attribute="$key" content="[^"]*"\\s*/?>'), "");
  }
  final written = [for (final (attribute, key, value) in tags) '<meta $attribute="$key" content="$value"/>'].join();
  return result.replaceFirst("</head>", "$written</head>");
}
