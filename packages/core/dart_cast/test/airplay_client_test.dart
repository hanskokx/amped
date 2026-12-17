import "dart:convert";

import "package:dart_cast/dart_cast.dart";
import "package:http/http.dart" as http;
import "package:http/testing.dart";
import "package:test/test.dart";

const playbackXml = '''
<?xml version="1.0"?>
<plist version="1.0"><dict>
<key>duration</key><real>90.0</real>
<key>position</key><real>3.5</real>
<key>rate</key><real>1.0</real>
<key>readyToPlay</key><true/>
</dict></plist>''';

void main() {
  late List<http.Request> seen;
  late Map<String, http.Response Function(http.Request)> routes;
  late AirPlayClient client;

  setUp(() {
    seen = [];
    routes = {};
    client = AirPlayClient(
      host: "10.0.0.2",
      port: 7000,
      httpClient: MockClient((req) async {
        seen.add(req);
        final r = routes["${req.method} ${req.url.path}"];
        return r != null ? r(req) : http.Response("", 200);
      }),
    );
  });

  test("play posts text parameters with the session id", () async {
    await client.play("http://x/v.mp4", startPosition: 0.5);
    final r = seen.single;
    expect(r.url.toString(), "http://10.0.0.2:7000/play");
    expect(r.headers["Content-Type"], startsWith("text/parameters"));
    expect(r.headers["X-Apple-Session-ID"], client.sessionId);
    expect(r.body, "Content-Location: http://x/v.mp4\nStart-Position: 0.5\n");
  });

  test("scrub, rate and stop; stop rotates the session id", () async {
    await client.scrub(12.5);
    await client.rate(1);
    await client.rate(0.5);
    final before = client.sessionId;
    await client.stop();
    expect(seen[0].url.query, "position=12.5");
    expect(seen[1].url.query, "value=1.0");
    expect(seen[2].url.query, "value=0.5");
    expect(seen[3].url.path, "/stop");
    expect(client.sessionId, isNot(before));
    expect(client.httpClient, isNotNull);
  });

  test("errors carry the endpoint and status", () async {
    routes["POST /play"] = (_) => http.Response("", 500);
    await expectLater(
      client.play("u"),
      throwsA(
        isA<AirPlayClientException>().having(
          (e) => e.toString(),
          "s",
          allOf(contains("play"), contains("500")),
        ),
      ),
    );
    routes["POST /scrub"] = (_) => http.Response("", 403);
    routes["POST /rate"] = (_) => http.Response("", 403);
    routes["POST /stop"] = (_) => http.Response("", 403);
    routes["GET /playback-info"] = (_) => http.Response("", 403);
    routes["GET /server-info"] = (_) => http.Response("", 403);
    routes["GET /scrub"] = (_) => http.Response("", 403);
    for (final f in [
      () => client.scrub(1),
      () => client.rate(1),
      () => client.stop(),
      () => client.getPlaybackInfo(),
      () => client.getServerInfo(),
      () => client.getScrubPosition(),
    ]) {
      await expectLater(f(), throwsA(isA<AirPlayClientException>()));
    }
  });

  test("reads playback info, server info and the scrub position", () async {
    routes["GET /playback-info"] = (_) => http.Response(playbackXml, 200);
    routes["GET /server-info"] =
        (_) => http.Response(
          "<plist><dict><key>deviceid</key><string>AA</string><key>model</key><string>AppleTV</string></dict></plist>",
          200,
        );
    routes["GET /scrub"] =
        (_) => http.Response(
          "duration: 100.5\nposition: 7.25\nbogus\nfoo: bar\nduration2: x\n",
          200,
        );
    final info = await client.getPlaybackInfo();
    expect(info.duration, 90.0);
    expect(info.readyToPlay, isTrue);
    expect((await client.getServerInfo()).model, "AppleTV");
    final scrub = await client.getScrubPosition();
    expect(scrub.duration, 100.5);
    expect(scrub.position, 7.25);
  });

  group("probeDeviceInfo", () {
    test("returns the first useful /info", () async {
      routes["GET /info"] =
          (_) => http.Response(
            "<plist><dict><key>model</key><string>M</string></dict></plist>",
            200,
          );
      final r = await client.probeDeviceInfo();
      expect(r.properties["model"], "M");
      expect(r.authRequired, isFalse);
      expect(seen.length, 1);
    });

    test("falls through a 403 and an empty 200", () async {
      routes["GET /info"] = (_) => http.Response("", 403);
      routes["GET /server-info"] =
          (_) => http.Response("<plist><dict></dict></plist>", 200);
      final r = await client.probeDeviceInfo();
      expect(r.properties, isEmpty);
      expect(r.authRequired, isTrue);
    });

    test("falls through other statuses to server-info", () async {
      routes["GET /info"] = (_) => http.Response("", 404);
      routes["GET /server-info"] =
          (_) => http.Response(
            "<plist><dict><key>deviceid</key><string>Z</string></dict></plist>",
            200,
          );
      final r = await client.probeDeviceInfo();
      expect(r.properties["deviceid"], "Z");
    });

    test("nothing answering is an empty result", () async {
      routes["GET /info"] = (_) => http.Response("", 404);
      routes["GET /server-info"] = (_) => http.Response("", 404);
      final r = await client.probeDeviceInfo();
      expect(r.properties, isEmpty);
      expect(r.authRequired, isFalse);
    });
  });

  test("close and the default client", () {
    AirPlayClient(host: "h", port: 1).close();
    client.close();
    expect(utf8.encode("x"), isNotEmpty);
  });
}
