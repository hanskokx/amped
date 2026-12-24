import "dart:async";
import "dart:convert";
import "dart:io";

import "package:amped_font_builder/builder.dart";
import "package:build/build.dart";
import "package:test/test.dart";

class _Step implements BuildStep {
  _Step(this.manifest);

  final String manifest;
  final Map<AssetId, List<int>> written = {};

  @override
  AssetId get inputId => AssetId("amped_fallback_fonts", "lib/fonts.json");

  @override
  Future<String> readAsString(AssetId id, {Encoding encoding = utf8}) async =>
      manifest;

  @override
  Future<void> writeAsBytes(AssetId id, FutureOr<List<int>> bytes) async {
    written[id] = await bytes;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  late HttpServer server;
  late Directory work;
  late Directory cache;
  final body = utf8.encode("font bytes");

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      if (request.uri.path == "/missing") {
        request.response.statusCode = 404;
      } else if (request.uri.path == "/other") {
        request.response.add(utf8.encode("something else"));
      } else {
        request.response.add(body);
      }
      await request.response.close();
    });
    work = Directory.systemTemp.createTempSync("amped_fonts");
    cache = Directory("${work.path}/cache");
  });

  tearDown(() async {
    await server.close(force: true);
    work.deleteSync(recursive: true);
  });

  String manifest(String path, String sha) => jsonEncode({
    "files": [
      {
        "file": "A.ttf",
        "family": "A",
        "url": "http://127.0.0.1:${server.port}$path",
        "sha256": sha,
      },
    ],
  });

  test(
    "a download is checked against its pin and kept for the next build",
    () async {
      final sha = sha256Of(body);
      final step = _Step(manifest("/a", sha));
      await fallbackFonts(const BuilderOptions({}), cache: cache).build(step);
      expect(step.written.values.single, body);
      expect(step.written.keys.single.path, "lib/fonts/A.ttf");
      expect(File("${cache.path}/$sha").existsSync(), isTrue);

      // The second build needs no server.
      final again = _Step(manifest("/a", sha));
      await server.close(force: true);
      await fallbackFonts(const BuilderOptions({}), cache: cache).build(again);
      expect(again.written.values.single, body);
    },
  );

  test("a cached file that no longer matches is fetched again", () async {
    final sha = sha256Of(body);
    cache.createSync(recursive: true);
    File("${cache.path}/$sha").writeAsStringSync("rotten");
    final step = _Step(manifest("/a", sha));
    await fallbackFonts(const BuilderOptions({}), cache: cache).build(step);
    expect(step.written.values.single, body);
  });

  test("a file that is not the pinned one stops the build", () {
    final step = _Step(manifest("/other", sha256Of(body)));
    expect(
      fallbackFonts(const BuilderOptions({}), cache: cache).build(step),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          "message",
          contains("not the pinned file"),
        ),
      ),
    );
  });

  test("a download that fails says how to fetch the fonts", () {
    final step = _Step(manifest("/missing", sha256Of(body)));
    expect(
      fallbackFonts(const BuilderOptions({}), cache: cache).build(step),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          "message",
          contains("Could not download"),
        ),
      ),
    );
  });

  test("a refused download is taken from the mirror", () async {
    final sha = sha256Of(body);
    final step = _Step(manifest("/missing", sha));
    await fallbackFonts(
      const BuilderOptions({}),
      cache: cache,
      mirror: (url) => url.replaceFirst("/missing", "/a"),
    ).build(step);
    expect(step.written.values.single, body);
    expect(File("${cache.path}/$sha").existsSync(), isTrue);
  });

  test("the mirror of a file on GitHub is the same commit on jsDelivr", () {
    expect(
      jsDelivrMirror(
        "https://raw.githubusercontent.com/google/fonts/abc123/ofl/A%5Bx%5D.ttf",
      ),
      "https://cdn.jsdelivr.net/gh/google/fonts@abc123/ofl/A%5Bx%5D.ttf",
    );
    expect(jsDelivrMirror("https://example.com/A.ttf"), isNull);
  });

  test("the extensions name every output", () {
    final builder = fallbackFonts(const BuilderOptions({}), cache: cache);
    expect(
      builder.buildExtensions["fonts.json"],
      contains("fonts/NotoEmoji.ttf"),
    );
  });

  test("download returns what the server sends", () async {
    expect(await download("http://127.0.0.1:${server.port}/x"), body);
    await expectLater(
      download("http://127.0.0.1:${server.port}/missing"),
      throwsA(isA<HttpException>()),
    );
  });

  test("a font file copies with a new address", () {
    const file = FontFile(file: "A.ttf", url: "u", sha256: "s", family: "A");
    final copy = file.copyWith(url: "v");
    expect(copy.url, "v");
    expect(copy.sha256, "s");
    expect(copy.family, "A");
    expect(file.copyWith(sha256: "t").sha256, "t");
  });
}
