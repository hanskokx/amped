import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:flutter_test/flutter_test.dart";

import "fakes.dart";

void main() {
  final toc = twoTrackToc();

  test("a known disc has its album, artist, year and track names", () async {
    final http = FakeHttp({"discid/": ok(discAnswer(toc.musicBrainzDiscId))});
    final api = DiscLookupApi(http: http.call, interval: Duration.zero);

    final result = await api.lookUp(toc);

    final metadata = result.value!;
    expect(metadata.source, DiscMetadataSource.musicBrainz);
    expect(metadata.album, "Kind of Blue");
    expect(metadata.artist, "Miles Davis");
    expect(metadata.year, 1959);
    expect(metadata.releaseId, "release-1");
    expect(metadata.track(1)!.title, "So What");
    expect(metadata.track(1)!.artist, isNull, reason: "the album's artist");
    expect(metadata.track(2)!.artist, "Miles Davis & Co");
    expect(http.asked.single.path, endsWith(toc.musicBrainzDiscId));
    expect(http.asked.single.queryParameters["fmt"], "json");
  });

  test("an unknown disc is no failure", () async {
    final api = DiscLookupApi(
      http: FakeHttp({}).call,
      interval: Duration.zero,
    );
    final result = await api.lookUp(toc);
    expect(result.isSuccess, isTrue);
    expect(result.value, isNull);
  });

  test("a server that fails is a network error", () async {
    final api = DiscLookupApi(
      http: (_) async => DiscHttpResponse(503, Uint8List(0)),
      interval: Duration.zero,
    );
    expect((await api.lookUp(toc)).isFailure, isTrue);
  });

  test("MusicBrainz is asked once at a time, an interval apart", () async {
    final times = <DateTime>[];
    final api = DiscLookupApi(
      http: (uri) async {
        times.add(DateTime.now());
        return DiscHttpResponse(404, Uint8List(0));
      },
      interval: const Duration(milliseconds: 150),
    );
    await Future.wait([api.lookUp(toc), api.lookUp(toc)]);
    expect(
      times[1].difference(times[0]),
      greaterThanOrEqualTo(const Duration(milliseconds: 140)),
    );
  });

  test("the cover is the front of the release, or nothing", () async {
    final http = FakeHttp({
      "release/with/front-500": DiscHttpResponse(
        200,
        Uint8List.fromList([1, 2, 3]),
      ),
    });
    final api = DiscLookupApi(http: http.call, interval: Duration.zero);
    expect((await api.cover("with")).value, [1, 2, 3]);
    expect((await api.cover("without")).value, isNull);
  });

  test("the real client names the app and nothing else", () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    String? agent;
    server.listen((request) {
      agent = request.headers.value(HttpHeaders.userAgentHeader);
      request.response
        ..statusCode = 200
        ..write("hello")
        ..close();
    });
    final response = await ioDiscHttp(
      Uri.parse("http://127.0.0.1:${server.port}/x"),
    );
    expect(utf8.decode(response.body), "hello");
    expect(agent, startsWith("amped/"));
    expect(agent, isNot(contains("@")));
  });
}
