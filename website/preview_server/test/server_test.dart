import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:amped_preset/amped_preset.dart";
import "package:amped_preview_server/picture.dart";
import "package:amped_preview_server/server.dart";
import "package:test/test.dart";

/// The tags the site's studio page has, as Jaspr writes them.
const String page = """
<!DOCTYPE html>
<html>
  <head>
    <base href="/"/>
    <meta property="og:image" content="https://www.amped-player.com/images/amped-square.png"/>
    <meta property="og:image:width" content="512"/>
    <meta property="og:image:height" content="512"/>
    <meta property="og:image:alt" content="The Amped icon"/>
    <meta name="twitter:card" content="summary"/>
    <title>
Amped - Visualizer Studio</title>
    <meta name="description" content="Write presets in your browser."/>
  </head>
  <body>studio</body>
</html>
""";

String source({String name = "Seraph", String extra = "author: Hans Kokx\ndescription: Silk ribbons.\n"}) =>
    "amped-preset 1\nname: $name\n$extra\n[shape dot]\npoints: 2\nx = i\ny = 0\n";

Future<String> payload(SharedPreset shared) async =>
    (await ShareLink.fragment(shared, (bytes) async => gzip.encode(bytes))).substring(2);

class _Broken extends Painter {
  @override
  Future<Uint8List?> paint(SharedPreset shared) async => throw StateError("broken");
}

void main() {
  late HttpServer server;
  late HttpClient client;

  setUp(() async {
    server = await serve(page: page, painter: Painter(), port: 0);
    client = HttpClient();
  });

  tearDown(() async {
    client.close(force: true);
    await server.close(force: true);
  });

  Future<(HttpClientResponse, List<int>)> fetch(String path, {String method = "GET"}) async {
    final request = await client.openUrl(method, Uri.parse("http://localhost:${server.port}$path"));
    request.followRedirects = false;
    final response = await request.close();
    return (response, await response.expand((chunk) => chunk).toList());
  }

  Future<String> html(String path) async => utf8.decode((await fetch(path)).$2);

  /// The content of each meta tag, by its property or name.
  Map<String, String> tags(String body) => {
    for (final match in RegExp(r'<meta (?:property|name)="([^"]+)" content="([^"]*)"').allMatches(body))
      match[1]!: match[2]!,
  };

  String title(String body) => RegExp(r"<title>([^<]*)</title>").firstMatch(body)![1]!.trim();

  test("a shared preset has its name, author, description and picture", () async {
    final p = await payload(SharedPreset(source: source(), file: "Angel.ampvis"));
    final body = await html("/s?p=$p");
    final meta = tags(body);
    expect(title(body), "Seraph by Hans Kokx");
    expect(meta["og:title"], "Seraph by Hans Kokx");
    expect(meta["og:image:alt"], "Seraph by Hans Kokx");
    expect(meta["og:description"], "Silk ribbons.");
    expect(meta["description"], "Silk ribbons.");
    expect(meta["og:image"], "https://www.amped-player.com/s.webp?p=$p");
    expect(meta["og:image:width"], "1200");
    expect(meta["og:image:height"], "630");
    expect(meta["twitter:card"], "summary_large_image");
    expect('og:image"'.allMatches(body), hasLength(1));
    expect("<title>".allMatches(body), hasLength(1));
  });

  test("without an author or description, the name and the page's own", () async {
    final p = await payload(SharedPreset(source: source(extra: "")));
    final meta = tags(await html("/s?p=$p"));
    expect(meta["og:title"], "Seraph");
    expect(meta["og:description"], "Write presets in your browser.");
  });

  test("what a posting app adds to the link is left aside", () async {
    final p = await payload(SharedPreset(source: source()));
    final meta = tags(await html("/s?p=$p&utm_source=x"));
    expect(meta["og:title"], "Seraph by Hans Kokx");
    expect(meta["og:image"], "https://www.amped-player.com/s.webp?p=$p");
  });

  test("a cut or missing preset gives the page as it is", () async {
    final p = await payload(SharedPreset(source: source()));
    for (final path in ["/s?p=${p.substring(0, 40)}", "/s", "/s?p=%FF", "/s?p=!!"]) {
      final (response, body) = await fetch(path);
      expect(response.statusCode, 200, reason: path);
      expect(utf8.decode(body), page, reason: path);
    }
  });

  test("a preset's words can't leave their tags", () async {
    const hostile = '"><script>';
    final p = await payload(
      SharedPreset(
        source: source(name: hostile, extra: "author: $hostile\ndescription: $hostile</title>\n"),
      ),
    );
    final body = await html("/s?p=$p");
    expect(body, isNot(contains("<script>")));
    expect(body, contains("&lt;script&gt;"));
  });

  test("a preset built to break the reader gives the page as it is", () async {
    final deep = "${"(" * 30000}1${")" * 30000}";
    final p = await payload(SharedPreset(source: "amped-preset 1\nname: Deep\n[frame]\nfade = $deep\n"));
    final (response, body) = await fetch("/s?p=$p");
    expect(response.statusCode, 200);
    expect(utf8.decode(body), page);
  });

  test("a crawler's HEAD gets the headers alone", () async {
    final p = await payload(SharedPreset(source: source()));
    for (final (path, type) in [("/s?p=$p", "text/html"), ("/s.webp?p=$p", "image/webp")]) {
      final (response, body) = await fetch(path, method: "HEAD");
      expect(response.statusCode, 200);
      expect(response.headers.contentType?.mimeType, type);
      expect(body, isEmpty);
    }
  });

  test("the picture is a cached WebP", () async {
    final p = await payload(SharedPreset(source: source()));
    final (response, body) = await fetch("/s.webp?p=$p");
    expect(response.statusCode, 200);
    expect(response.headers.contentType?.mimeType, "image/webp");
    expect(response.headers.value("cache-control"), "public, max-age=86400");
    expect(body.sublist(8, 12), "WEBP".codeUnits);
  });

  test("a picture that can't be drawn is the Amped icon", () async {
    for (final path in ["/s.webp?p=junk", "/s.webp"]) {
      final (response, _) = await fetch(path);
      expect(response.statusCode, 302);
      expect(response.headers.value("location"), "/images/amped-square.png");
    }
  });

  test("an error nothing expected is answered, and the server stays up", () async {
    final broken = await serve(page: page, painter: _Broken(), port: 0);
    addTearDown(() => broken.close(force: true));
    final p = await payload(SharedPreset(source: source()));
    Future<int> status(String path) async {
      final request = await client.openUrl("GET", Uri.parse("http://localhost:${broken.port}$path"));
      request.followRedirects = false;
      final response = await request.close();
      await response.drain<void>();
      return response.statusCode;
    }

    expect(await status("/s.webp?p=$p"), 302);
    expect(await status("/s?p=$p"), 200);
  });

  test("nothing else is served", () async {
    expect((await fetch("/studio")).$1.statusCode, 404);
    expect((await fetch("/s", method: "POST")).$1.statusCode, 405);
  });
}
