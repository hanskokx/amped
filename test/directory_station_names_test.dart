import "dart:io";

import "package:amped/src/app/directory_station_names.dart";
import "package:amped_radio/amped_radio.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  setUpAll(() => HttpOverrides.global = null);
  late HttpServer server;
  late List<Uri> requests;
  late int status;
  late String Function(Uri url) answer;

  setUp(() async {
    requests = [];
    status = 200;
    answer = (_) => "[]";
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      requests.add(request.uri);
      request.response
        ..statusCode = status
        ..write(answer(request.uri));
      await request.response.close();
    });
  });
  tearDown(() => server.close(force: true));

  DirectoryStationNames names({RadioStation? Function(String url)? known}) =>
      DirectoryStationNames(
        directory: RadioBrowserApi(
          base: Uri.parse("http://127.0.0.1:${server.port}"),
        ),
        known: known,
      );

  test("names the streams the directory knows", () async {
    answer = (url) => url.queryParameters["url"] == "http://x/s"
        ? '[{"stationuuid":"u1","name":"Christmas Hits","url":"http://x/s"}]'
        : "[]";
    final found = await names().namesFor(["http://x/s", "http://y/t"]);
    expect(found, {"http://x/s": "Christmas Hits"});
    expect(requests.map((r) => r.queryParameters["url"]), [
      "http://x/s",
      "http://y/t",
    ]);
  });

  test("leaves out what is no stream", () async {
    final found = await names().namesFor([
      "ftp://x/s",
      "/music/a.mp3",
      "amped-source://s/1",
    ]);
    expect(found, isEmpty);
    expect(requests, isEmpty);
  });

  test("takes a station the app knows without asking", () async {
    const jazz = RadioStation(
      id: "x:1",
      name: "Jazz FM",
      streamUrl: "http://x/s",
    );
    final found = await names(
      known: (url) => url == "http://x/s" ? jazz : null,
    ).namesFor(["http://x/s"]);
    expect(found, {"http://x/s": "Jazz FM"});
    expect(requests, isEmpty);
  });

  test("asks each address once and tries a miss again", () async {
    answer = (_) => "[]";
    expect(await names().namesFor(["http://x/s"]), isEmpty);
    answer = (_) =>
        '[{"stationuuid":"u1","name":"Christmas Hits","url":"http://x/s"}]';
    final again = names();
    expect(await again.namesFor(["http://x/s"]), {
      "http://x/s": "Christmas Hits",
    });
    expect(await again.namesFor(["http://x/s"]), {
      "http://x/s": "Christmas Hits",
    });
    expect(requests, hasLength(2));
  });

  test("a failure names nothing", () async {
    status = 503;
    expect(await names().namesFor(["http://x/s"]), isEmpty);
  });
}
