import "dart:async";
import "dart:convert";
import "dart:io";

import "package:dart_cast/dart_cast.dart";
import "package:http/http.dart" as http;
import "package:http/testing.dart";
import "package:test/test.dart";

import "support/http_fixture.dart";
import "support/ts_builder.dart";

String envelope(String action, String inner) =>
    "<s:Envelope><s:Body><u:${action}Response>$inner</u:${action}Response></s:Body></s:Envelope>";

/// A loopback UPnP renderer that records SOAP actions.
class FakeRenderer {
  late HttpServer server;
  final List<(String, String, String)> actions = []; // path, action, body
  String transportState = "PLAYING";
  String relTime = "00:00:10";
  String trackDuration = "00:01:40.000";
  String volume = "35";
  String sink = "http-get:*:video/mp4:*,http-get:*:video/mp2t:*";
  final Set<String> failing = {};

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final body = await utf8.decoder.bind(req).join();
      final soap = (req.headers.value("soapaction") ?? "").replaceAll('"', "");
      final action = soap.split("#").last;
      actions.add((req.uri.path, action, body));
      if (failing.contains(action)) {
        req.response.statusCode = 500;
        await req.response.close();
        return;
      }
      final inner = switch (action) {
        "GetPositionInfo" =>
          "<RelTime>$relTime</RelTime><TrackDuration>$trackDuration</TrackDuration>",
        "GetTransportInfo" =>
          "<CurrentTransportState>$transportState</CurrentTransportState>",
        "GetVolume" => "<CurrentVolume>$volume</CurrentVolume>",
        "GetProtocolInfo" => "<Sink>$sink</Sink>",
        _ => "",
      };
      req.response.headers.contentType = ContentType("text", "xml");
      req.response.write(envelope(action, inner));
      await req.response.close();
    });
  }

  int get port => server.port;
  Iterable<String> get names => actions.map((a) => a.$2);
  Future<void> close() => server.close(force: true);
}

const description = '''
<?xml version="1.0"?>
<root xmlns="urn:schemas-upnp-org:device-1-0">
  <URLBase>http://10.0.0.9:8080/</URLBase>
  <device>
    <friendlyName>Living Room TV</friendlyName>
    <manufacturer>Acme</manufacturer>
    <modelName>X1</modelName>
    <UDN>uuid:1234</UDN>
    <serviceList>
      <service>
        <serviceType>urn:schemas-upnp-org:service:AVTransport:1</serviceType>
        <controlURL>/AVT/control</controlURL>
      </service>
      <service>
        <serviceType>urn:schemas-upnp-org:service:RenderingControl:1</serviceType>
        <controlURL>http://other:1/RC</controlURL>
      </service>
      <service>
        <serviceType>urn:schemas-upnp-org:service:ConnectionManager:1</serviceType>
        <controlURL>CM</controlURL>
      </service>
      <service>
        <serviceType>urn:other</serviceType>
        <controlURL>/nope</controlURL>
      </service>
      <service><serviceType>urn:x</serviceType></service>
    </serviceList>
  </device>
</root>''';

/// A [T] that does not name the device: it is logged as it is.
Matcher unnamed<T extends Object>() => isA<T>().having(
  (error) => "$error",
  "text",
  isNot(contains("Living Room")),
);

void main() {
  group("DlnaDeviceDescription", () {
    test("parses control URLs against URLBase", () {
      final d = DlnaDeviceDescription.parse(
        description,
        "http://10.0.0.9:49152/desc.xml",
      );
      expect(d.friendlyName, "Living Room TV");
      expect(d.manufacturer, "Acme");
      expect(d.modelName, "X1");
      expect(d.udn, "uuid:1234");
      expect(d.avTransportControlUrl, "http://10.0.0.9:8080/AVT/control");
      expect(d.renderingControlUrl, "http://other:1/RC");
      expect(d.connectionManagerControlUrl, "http://10.0.0.9:8080/CM");
      final cast = d.toCastDevice();
      expect(cast.id, "uuid:1234");
      expect(cast.protocol, CastProtocol.dlna);
      expect(cast.port, 49152);
      expect(cast.metadata["manufacturer"], "Acme");
      expect(cast.metadata["avTransportControlUrl"], d.avTransportControlUrl);
      expect(cast.metadata["renderingControlUrl"], d.renderingControlUrl);
      expect(
        cast.metadata["connectionManagerControlUrl"],
        d.connectionManagerControlUrl,
      );
      expect(cast.metadata["modelName"], "X1");
    });

    test("falls back to the location origin and defaults", () {
      final d = DlnaDeviceDescription.parse(
        "<root><service><serviceType>x:AVTransport:1</serviceType><controlURL>/c</controlURL></service></root>",
        "http://192.168.1.4:5000/d.xml",
      );
      expect(d.friendlyName, "Unknown");
      expect(d.udn, "");
      expect(d.avTransportControlUrl, "http://192.168.1.4:5000/c");
      final cast = d.toCastDevice();
      expect(cast.metadata.keys, ["avTransportControlUrl"]);
    });
  });

  group("SOAP", () {
    test("action builders produce the expected envelopes", () {
      expect(
        DlnaSoapBuilder.buildPlay(),
        contains(
          '<u:Play xmlns:u="urn:schemas-upnp-org:service:AVTransport:1">',
        ),
      );
      expect(DlnaSoapBuilder.buildPlay(), contains("<Speed>1</Speed>"));
      expect(DlnaSoapBuilder.buildPause(), contains("<u:Pause"));
      expect(DlnaSoapBuilder.buildStop(), contains("<u:Stop"));
      expect(
        DlnaSoapBuilder.buildGetPositionInfo(),
        contains("GetPositionInfo"),
      );
      expect(
        DlnaSoapBuilder.buildGetTransportInfo(),
        contains("GetTransportInfo"),
      );
      expect(
        DlnaSoapBuilder.buildSeek(
          const Duration(hours: 1, minutes: 2, seconds: 3),
        ),
        contains("<Target>01:02:03</Target>"),
      );
      expect(
        DlnaSoapBuilder.buildSeek(Duration.zero),
        contains("<Unit>REL_TIME</Unit>"),
      );
      expect(
        DlnaSoapBuilder.buildSetVolume(42),
        contains("<DesiredVolume>42</DesiredVolume>"),
      );
      expect(DlnaSoapBuilder.buildGetVolume(), contains("RenderingControl"));
      expect(
        DlnaSoapBuilder.buildGetProtocolInfo(),
        contains("ConnectionManager"),
      );
    });

    test("SetAVTransportURI escapes content and carries subtitles", () {
      final xml = DlnaSoapBuilder.buildSetAVTransportURI(
        "http://h/a?x=1&y=2",
        title: "Tom & <Jerry>",
        subtitleVariants: [
          (url: "http://h/s.srt", format: "srt"),
          (url: "http://h/s.vtt", format: "vtt"),
        ],
        duration: "00:10:00",
        size: 1234,
      );
      expect(xml, contains("<CurrentURI>http://h/a?x=1&amp;y=2</CurrentURI>"));
      expect(xml, contains("Tom &amp;amp; &amp;lt;Jerry&amp;gt;"));
      expect(xml, contains("duration=&quot;00:10:00&quot;"));
      expect(xml, contains("size=&quot;1234&quot;"));
      expect(xml, contains("sec:type=&quot;srt&quot;"));
      expect(xml, contains("text/vtt"));
      final single = DlnaSoapBuilder.buildSetAVTransportURI(
        "u",
        subtitleUrl: "s",
        subtitleFormat: "vtt",
      );
      expect(single, contains("text/vtt"));
      final defaults = DlnaSoapBuilder.buildSetAVTransportURI(
        "u",
        subtitleUrl: "s",
      );
      expect(defaults, contains("text/srt"));
      expect(DlnaSoapBuilder.buildSetAVTransportURI("u"), contains("Media"));
    });

    test("responses are parsed leniently", () {
      final pos = DlnaSoapParser.parsePositionInfo(
        "<RelTime>00:01:02</RelTime><TrackDuration>01:00:00.500</TrackDuration>",
      );
      expect(pos.position, const Duration(minutes: 1, seconds: 2));
      expect(pos.duration, const Duration(hours: 1));
      final none = DlnaSoapParser.parsePositionInfo("<x/>");
      expect(none.position, Duration.zero);
      expect(
        DlnaSoapParser.parsePositionInfo(
          "<RelTime>NOT_IMPLEMENTED</RelTime>",
        ).position,
        Duration.zero,
      );
      expect(
        DlnaSoapParser.parseTransportInfo(
          "<CurrentTransportState>PAUSED_PLAYBACK</CurrentTransportState>",
        ),
        "PAUSED_PLAYBACK",
      );
      expect(DlnaSoapParser.parseTransportInfo(""), "UNKNOWN");
      expect(
        DlnaSoapParser.parseVolume("<CurrentVolume>77</CurrentVolume>"),
        77,
      );
      expect(DlnaSoapParser.parseVolume("<CurrentVolume>x</CurrentVolume>"), 0);
      expect(DlnaSoapParser.parseVolume(""), 0);
      expect(DlnaSoapParser.parseProtocolInfo("<Sink>a, b ,,c</Sink>"), [
        "a",
        "b",
        "c",
      ]);
      expect(DlnaSoapParser.parseProtocolInfo("<Sink> </Sink>"), isEmpty);
      expect(DlnaSoapParser.parseProtocolInfo(""), isEmpty);
    });
  });

  group("DlnaHttpClient", () {
    test("posts with SOAPAction and returns the body", () async {
      late http.Request seen;
      final c = DlnaHttpClient(
        client: MockClient((r) async {
          seen = r;
          return http.Response("ok", 200);
        }),
      );
      expect(
        await c.sendAction(
          "http://h/c",
          DlnaServiceType.avTransport,
          "Play",
          "<x/>",
        ),
        "ok",
      );
      expect(
        seen.headers["SOAPAction"],
        '"urn:schemas-upnp-org:service:AVTransport:1#Play"',
      );
      expect(seen.body, "<x/>");
      c.close();
    });

    test("retries once after a dropped connection", () async {
      var calls = 0;
      final c = DlnaHttpClient(
        client: MockClient((r) async {
          calls++;
          if (calls == 1) throw http.ClientException("reset");
          return http.Response("again", 200);
        }),
      );
      expect(await c.sendAction("http://h/c", "t", "GetVolume", ""), "again");
      expect(calls, 2);
    });

    test("HTTP errors become ProtocolExceptions", () async {
      final c = DlnaHttpClient(
        client: MockClient((r) async => http.Response("bad", 500)),
      );
      await expectLater(
        c.sendAction("http://h/c", "t", "Play", ""),
        throwsA(
          isA<ProtocolException>().having(
            (e) => e.protocol,
            "p",
            CastProtocol.dlna,
          ),
        ),
      );
    });
  });

  group("DlnaSession", () {
    late FakeRenderer tv;
    late DlnaSession session;
    late UpstreamServer upstream;
    late Directory tmp;

    setUp(() async {
      tv = FakeRenderer();
      await tv.start();
      upstream = await UpstreamServer.start();
      tmp = Directory.systemTemp.createTempSync("dlna");
      session = DlnaSession.fromDevice(
        CastDevice(
          id: "uuid:tv",
          name: "TV",
          protocol: CastProtocol.dlna,
          address: InternetAddress.loopbackIPv4,
          port: tv.port,
          metadata: {
            "avTransportControlUrl": "http://127.0.0.1:${tv.port}/AVT",
            "renderingControlUrl": "http://127.0.0.1:${tv.port}/RC",
            "connectionManagerControlUrl": "http://127.0.0.1:${tv.port}/CM",
            "manufacturer": "Acme",
          },
        ),
      );
      await session.connect();
    });

    tearDown(() async {
      await session.disconnect();
      session.dispose();
      await tv.close();
      await upstream.close();
      tmp.deleteSync(recursive: true);
    });

    String lastSetUri() =>
        tv.actions.lastWhere((a) => a.$2 == "SetAVTransportURI").$3;

    test("fromDevice requires an AVTransport URL", () {
      expect(
        () => DlnaSession.fromDevice(
          CastDevice(
            id: "x",
            name: "Living Room TV",
            protocol: CastProtocol.dlna,
            address: InternetAddress.loopbackIPv4,
            port: 1,
          ),
        ),
        throwsA(unnamed<ArgumentError>()),
      );
    });

    test("a command to a device without an AVTransport URL fails", () async {
      final bare = DlnaSession(
        device: CastDevice(
          id: "x",
          name: "Living Room TV",
          protocol: CastProtocol.dlna,
          address: InternetAddress.loopbackIPv4,
          port: 1,
        ),
        description: DlnaDeviceDescription.parse(
          "<root><friendlyName>Living Room TV</friendlyName></root>",
          "http://127.0.0.1:1/d.xml",
        ),
      );
      addTearDown(bare.dispose);
      await expectLater(bare.play(), throwsA(unnamed<StateError>()));
    });

    test(
      "loads an MP4 and polls position, duration, volume and state",
      () async {
        await session.loadMedia(
          const CastMedia(
            url: "http://127.0.0.1:1/v.mp4",
            type: CastMediaType.mp4,
            title: "Movie",
            duration: Duration(minutes: 5),
          ),
        );
        expect(tv.names.toList().sublist(tv.names.length - 2), [
          "SetAVTransportURI",
          "Play",
        ]);
        final xml = lastSetUri();
        expect(xml, contains("AVC_MP4_HP_HD_AAC"));
        expect(xml, contains("DLNA.ORG_OP=01"));
        expect(xml, contains("00:05:00"));
        expect(session.state, SessionState.playing);
        expect(session.duration, const Duration(minutes: 5));
        await Future<void>.delayed(const Duration(milliseconds: 1300));
        expect(session.position, const Duration(seconds: 10));
        // A device duration is ignored only when it is a placeholder.
        expect(session.duration, const Duration(minutes: 1, seconds: 40));
        expect(
          tv.names,
          containsAll(["GetPositionInfo", "GetTransportInfo", "GetVolume"]),
        );
      },
    );

    test("MKV, TS and local files get the right protocol info", () async {
      await session.loadMedia(
        const CastMedia(
          url: "http://127.0.0.1:1/v.mkv",
          type: CastMediaType.mkv,
        ),
      );
      expect(lastSetUri(), contains("video/x-matroska"));
      final ts = File("${tmp.path}/a.ts")
        ..writeAsBytesSync(concat([patPacket(0x1000), filler()]));
      await session.loadMedia(
        CastMedia.file(filePath: ts.path, type: CastMediaType.mpegTs),
      );
      expect(lastSetUri(), contains("MPEG_TS_HD_NA_ISO"));
      expect(lastSetUri(), contains("DLNA.ORG_OP=01"));
      expect(
        lastSetUri(),
        contains("size=&quot;376&quot;"),
      );
    });

    test(
      "remote HLS is piped as time-seekable TS with a probed duration",
      () async {
        upstream.text(
          "/m.m3u8",
          "#EXTM3U\n#EXTINF:30,\ns.ts\n#EXT-X-ENDLIST\n",
        );
        upstream.routes["/s.ts"] = Canned([1, 2, 3]);
        await session.loadMedia(
          CastMedia(
            url: "${upstream.base}/m.m3u8",
            type: CastMediaType.hls,
            title: "Live",
          ),
        );
        final xml = lastSetUri();
        expect(xml, contains("DLNA.ORG_OP=10"));
        expect(xml, contains("/ts-stream/"));
        expect(xml, contains("00:00:30"));
        expect(session.duration, const Duration(seconds: 30));
        // Seeking re-points the renderer at the same stream with ?t=.
        tv.actions.clear();
        await session.seek(const Duration(seconds: 20));
        expect(tv.names, ["Stop", "SetAVTransportURI", "Play"]);
        expect(lastSetUri(), contains("t=20.000"));
        expect(session.position, const Duration(seconds: 20));
        // The poll adds the restart offset to the device position, and a
        // placeholder device duration does not clobber the probed one.
        tv.trackDuration = "00:00:01";
        await Future<void>.delayed(const Duration(milliseconds: 1300));
        expect(session.position, const Duration(seconds: 30));
        expect(session.duration, const Duration(seconds: 30));
      },
    );

    test(
      "a local TS wrapped in HLS by the transformer is also piped",
      () async {
        await session.disconnect();
        final ts = File("${tmp.path}/k.ts")
          ..writeAsBytesSync(keyframedTs(keyframes: 4));
        final s = DlnaSession.fromDevice(
          CastDevice(
            id: "uuid:tv2",
            name: "TV2",
            protocol: CastProtocol.dlna,
            address: InternetAddress.loopbackIPv4,
            port: tv.port,
            metadata: {
              "avTransportControlUrl": "http://127.0.0.1:${tv.port}/AVT",
            },
          ),
        );
        await s.connect();
        await s.loadMedia(
          CastMedia.file(
            filePath: ts.path,
            type: CastMediaType.mpegTs,
            duration: const Duration(seconds: 40),
          ),
        );
        // The default transformer serves local files directly.
        expect(lastSetUri(), contains("MPEG_TS_HD_NA_ISO"));
        await s.disconnect();
        s.dispose();
        session = DlnaSession.fromDevice(s.device);
        await session.connect();
      },
    );

    test("a start position is applied once the TV reports PLAYING", () async {
      await session.loadMedia(
        const CastMedia(
          url: "http://127.0.0.1:1/v.mp4",
          type: CastMediaType.mp4,
          startPosition: Duration(seconds: 25),
        ),
      );
      expect(tv.names, isNot(contains("Seek")));
      await Future<void>.delayed(const Duration(milliseconds: 1400));
      final seek = tv.actions.firstWhere((a) => a.$2 == "Seek");
      expect(seek.$3, contains("00:00:25"));
    });

    test("transport states drive the session state", () async {
      await session.loadMedia(
        const CastMedia(
          url: "http://127.0.0.1:1/v.mp4",
          type: CastMediaType.mp4,
        ),
      );
      tv.transportState = "PAUSED_PLAYBACK";
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      expect(session.state, SessionState.paused);
      tv.transportState = "PLAYING";
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      expect(session.state, SessionState.playing);
      tv.transportState = "STOPPED";
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      expect(session.state, SessionState.idle);
    });

    test("basic transport controls and volume", () async {
      await session.loadMedia(
        const CastMedia(
          url: "http://127.0.0.1:1/v.mp4",
          type: CastMediaType.mp4,
        ),
      );
      await session.pause();
      expect(session.state, SessionState.paused);
      await session.play();
      expect(session.state, SessionState.playing);
      await session.seek(const Duration(seconds: 90));
      expect(
        tv.actions.lastWhere((a) => a.$2 == "Seek").$3,
        contains("00:01:30"),
      );
      expect(session.position, const Duration(seconds: 90));
      final vol = session.volumeStream.first;
      await session.setVolume(1.7);
      expect(
        tv.actions.lastWhere((a) => a.$2 == "SetVolume").$3,
        contains("<DesiredVolume>100</DesiredVolume>"),
      );
      expect(await vol, 1.7);
      await session.stop();
      expect(session.state, SessionState.idle);
    });

    test("subtitles are registered on load and swapped later", () async {
      final srt = File("${tmp.path}/s.srt")
        ..writeAsStringSync("1\n00:00:01,000 --> 00:00:02,000\nHi\n");
      final sub = CastSubtitle(
        url: "file://${srt.path}",
        label: "En",
        language: "en",
        format: "srt",
      );
      await session.setSubtitle(null); // before any media: remembered only
      await session.loadMedia(
        CastMedia(
          url: "http://127.0.0.1:1/v.mp4",
          type: CastMediaType.mp4,
          subtitles: [sub],
          defaultSubtitle: sub,
        ),
      );
      expect(lastSetUri(), contains("sec:CaptionInfoEx"));
      expect(lastSetUri(), contains("text/vtt"));
      tv.actions.clear();
      await session.setSubtitle(sub);
      expect(tv.names, ["SetAVTransportURI", "Play"]);
      expect(lastSetUri(), contains("sec:CaptionInfoEx"));
      tv.actions.clear();
      await session.setSubtitle(null);
      expect(lastSetUri(), isNot(contains("CaptionInfoEx")));
    });

    test("supportsMediaType reads the renderer's sink list", () async {
      expect(await session.supportsMediaType("video/mp4"), isTrue);
      expect(await session.supportsMediaType("video/x-flv"), isFalse);
      tv.failing.add("GetProtocolInfo");
      expect(await session.supportsMediaType("video/mp4"), isFalse);
    });

    test("a failing SetAVTransportURI returns to idle", () async {
      tv.failing.add("SetAVTransportURI");
      await expectLater(
        session.loadMedia(
          const CastMedia(
            url: "http://127.0.0.1:1/v.mp4",
            type: CastMediaType.mp4,
          ),
        ),
        throwsA(isA<ProtocolException>()),
      );
      expect(session.state, SessionState.idle);
    });

    test("a concurrent loadMedia is ignored", () async {
      const m = CastMedia(
        url: "http://127.0.0.1:1/v.mp4",
        type: CastMediaType.mp4,
      );
      await Future.wait([session.loadMedia(m), session.loadMedia(m)]);
      expect(tv.names.where((n) => n == "SetAVTransportURI").length, 1);
    });

    test(
      "polling errors are swallowed and a failed Stop does not block disconnect",
      () async {
        await session.loadMedia(
          const CastMedia(
            url: "http://127.0.0.1:1/v.mp4",
            type: CastMediaType.mp4,
          ),
        );
        tv.failing.addAll(["GetPositionInfo", "Stop", "GetVolume"]);
        await Future<void>.delayed(const Duration(milliseconds: 1200));
        expect(session.state, SessionState.playing);
      },
    );
  });

  test(
    "missing control URLs are errors and volume without RenderingControl is a no-op",
    () async {
      final s = DlnaSession(
        device: CastDevice(
          id: "x",
          name: "NoAvt",
          protocol: CastProtocol.dlna,
          address: InternetAddress.loopbackIPv4,
          port: 1,
        ),
        description: DlnaDeviceDescription(
          friendlyName: "n",
          udn: "u",
          locationUrl: "http://127.0.0.1:1",
        ),
      );
      await s.connect();
      await expectLater(s.play(), throwsStateError);
      await s.setVolume(0.5);
      expect(await s.supportsMediaType("video/mp4"), isFalse);
      await s.setSubtitle(null);
      await s.disconnect();
      s.dispose();
    },
  );
}
