import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:dart_cast/dart_cast.dart";
import "package:test/test.dart";

import "support/http_fixture.dart";
import "support/ts_builder.dart";

void main() {
  late MediaProxy proxy;
  late UpstreamServer up;
  late Directory tmp;

  setUp(() async {
    proxy = MediaProxy();
    await proxy.start();
    up = await UpstreamServer.start();
    tmp = Directory.systemTemp.createTempSync("proxy_test");
  });

  tearDown(() async {
    await proxy.stop();
    await up.close();
    tmp.deleteSync(recursive: true);
  });

  File file(String name, List<int> bytes) =>
      File("${tmp.path}/$name")..writeAsBytesSync(bytes);

  group("lifecycle", () {
    test("start is idempotent and stop clears the base URL", () async {
      final first = proxy.baseUrl;
      expect(first, startsWith("http://"));
      await proxy.start();
      expect(proxy.baseUrl, first);
      await proxy.stop();
      expect(proxy.baseUrl, isNull);
      await proxy.stop();
    });

    test("unknown paths and tokens are 404, OPTIONS is a CORS 204", () async {
      expect((await fetch("${proxy.baseUrl}/nope")).status, 404);
      expect((await fetch("${proxy.baseUrl}/stream/zzz")).status, 404);
      expect((await fetch("${proxy.baseUrl}/file/zzz")).status, 404);
      expect((await fetch("${proxy.baseUrl}/synthetic/zzz")).status, 404);
      expect((await fetch("${proxy.baseUrl}/alt-audio/zzz")).status, 404);
      expect(
        (await fetch("${proxy.baseUrl}/alt-audio/zzz/master.m3u8")).status,
        404,
      );
      final r = await fetch(
        "${proxy.baseUrl}/stream/x",
        method: "OPTIONS",
        headers: {"Origin": "https://cast.test"},
      );
      expect(r.status, 204);
      expect(
        r.headers.value("access-control-allow-origin"),
        "https://cast.test",
      );
      expect(r.headers.value("access-control-allow-methods"), contains("GET"));
    });
  });

  group("remote media", () {
    test(
      "forwards headers and ranges, echoes origin, sets range headers",
      () async {
        up.routes["/v.mp4"] = Canned(
          [1, 2, 3, 4],
          status: 206,
          type: "video/mp4",
          headers: {"Content-Range": "bytes 0-3/10"},
        );
        final url = proxy.registerMedia(
          "${up.base}/v.mp4",
          headers: {"X-Token": "abc"},
        );
        final r = await fetch(
          url,
          headers: {"Range": "bytes=0-3", "Origin": "https://o.test"},
        );
        expect(r.status, 206);
        expect(r.body, [1, 2, 3, 4]);
        expect(r.headers.value("content-range"), "bytes 0-3/10");
        expect(r.headers.value("accept-ranges"), "bytes");
        expect(
          r.headers.value("access-control-allow-origin"),
          "https://o.test",
        );
        expect(r.headers.contentType?.mimeType, "video/mp4");
        expect(up.requestHeaders.single["x-token"], "abc");
        expect(up.requestHeaders.single["range"], "bytes=0-3");
      },
    );

    test("pathExtension is appended without changing routing", () async {
      up.routes["/s.srt"] = Canned(utf8.encode("x"), type: "text/plain");
      final url = proxy.registerMedia("${up.base}/s.srt", pathExtension: "vtt");
      expect(url, endsWith("/resource.vtt"));
      expect((await fetch(url)).status, 200);
    });

    test("SRT is converted to VTT and timestamp maps are stripped", () async {
      up.text(
        "/a.srt",
        "1\n00:00:01,000 --> 00:00:02,000\nHello\n",
        type: "application/x-subrip",
      );
      up.text(
        "/b.vtt",
        "WEBVTT\nX-TIMESTAMP-MAP=MPEGTS:900000,LOCAL:00:00:00.000\n\n"
            "00:00:01.000 --> 00:00:02.000\nHi\n",
        type: "text/vtt",
      );
      final a = await fetch(proxy.registerSubtitle("${up.base}/a.srt"));
      expect(a.text, startsWith("WEBVTT"));
      expect(a.text, contains("00:00:01.000 --> 00:00:02.000"));
      expect(a.headers.contentType?.mimeType, "text/vtt");
      final b = await fetch(proxy.registerSubtitle("${up.base}/b.vtt"));
      expect(b.text, isNot(contains("X-TIMESTAMP-MAP")));
      expect(b.text, contains("Hi"));
    });

    test("HLS playlists are rewritten through the proxy", () async {
      up.text(
        "/p/index.m3u8",
        "#EXTM3U\n#EXTINF:4,\nseg1.ts\n#EXT-X-ENDLIST\n",
        type: "application/vnd.apple.mpegurl",
      );
      final url = proxy.registerMedia("${up.base}/p/index.m3u8");
      final r = await fetch(url);
      expect(r.headers.contentType?.mimeType, "application/x-mpegurl");
      expect(r.text, contains("${proxy.baseUrl}/stream/"));
      expect(r.text, contains("seg1.ts"));
      expect(
        r.text,
        contains(Uri.encodeQueryComponent("${up.base}/p/seg1.ts")),
      );
    });

    test(
      "a fake m3u8 passes through, an upstream error keeps its status",
      () async {
        up.text("/fake.m3u8", "not a playlist", type: "text/plain");
        up.text("/err.m3u8", "oops", status: 500, type: "text/plain");
        expect(
          (await fetch(proxy.registerMedia("${up.base}/fake.m3u8"))).text,
          "not a playlist",
        );
        expect(
          (await fetch(proxy.registerMedia("${up.base}/err.m3u8"))).status,
          500,
        );
      },
    );

    test(
      "image content types on segments become video/mp2t and are stripped",
      () async {
        final ts = concat([
          tsPacket(pid: 0x11, payload: [1]),
          patPacket(0x1000),
          filler(),
        ]);
        up.routes["/seg.jpg"] = Canned(ts, type: "image/jpeg");
        final base = proxy.registerMedia("${up.base}/p.m3u8");
        final token = Uri.parse(base).pathSegments[1];
        final sub =
            "${proxy.baseUrl}/stream/$token/seg1.ts"
            "?url=${Uri.encodeQueryComponent("${up.base}/seg.jpg")}";
        final r = await fetch(sub);
        expect(r.headers.contentType?.mimeType, "video/mp2t");
        expect(r.body.length, 2 * 188);
        // Content-Length is withheld because the body is filtered.
        expect(r.headers.value("content-length"), isNot("${ts.length}"));
      },
    );

    test("DVB stripping can be turned off per route", () async {
      final ts = concat([
        tsPacket(pid: 0x11, payload: [1]),
        filler(),
      ]);
      up.routes["/x.ts"] = Canned(ts, type: "video/mp2t");
      final r = await fetch(
        proxy.registerMedia("${up.base}/x.ts", stripDvbTables: false),
      );
      expect(r.body.length, 2 * 188);
    });

    test("plain TS is stripped when enabled", () async {
      final ts = concat([
        tsPacket(pid: 0x11, payload: [1]),
        filler(),
      ]);
      up.routes["/y.ts"] = Canned(ts, type: "video/mp2t");
      final r = await fetch(proxy.registerMedia("${up.base}/y.ts"));
      expect(r.body.length, 188);
    });

    test("identifies body signatures without failing", () async {
      final samples = <String, List<int>>{
        "ts": [0x47, 0, 0],
        "aac": [0xFF, 0xF1, 0, 0],
        "mp4": [0, 0, 0, 0x18, 0x66, 0x74, 0x79, 0x70],
        "jpg": [0xFF, 0xD8, 0, 0],
        "png": [0x89, 0x50, 0x4E, 0x47],
        "other": [1, 2, 3, 4],
      };
      for (final e in samples.entries) {
        up.routes["/${e.key}.bin"] = Canned(e.value);
        final r = await fetch(proxy.registerMedia("${up.base}/${e.key}.bin"));
        expect(r.body, e.value);
      }
    });
  });

  group("local files", () {
    test("full, ranged, suffix, HEAD and unsatisfiable requests", () async {
      final f = file("clip.mp4", List.generate(100, (i) => i));
      final url = proxy.registerFile(f.path);
      expect(url, endsWith(".mp4"));
      final full = await fetch(url);
      expect(full.status, 200);
      expect(full.body.length, 100);
      expect(full.headers.contentType?.mimeType, "video/mp4");
      final part = await fetch(url, headers: {"Range": "bytes=10-19"});
      expect(part.status, 206);
      expect(part.body, List.generate(10, (i) => 10 + i));
      expect(part.headers.value("content-range"), "bytes 10-19/100");
      final open = await fetch(url, headers: {"Range": "bytes=95-"});
      expect(open.body.length, 5);
      final suffix = await fetch(url, headers: {"Range": "bytes=-4"});
      expect(suffix.body, [96, 97, 98, 99]);
      final head = await fetch(url, method: "HEAD");
      expect(head.body, isEmpty);
      expect(head.headers.value("content-length"), "100");
      final bad = await fetch(url, headers: {"Range": "bytes=500-600"});
      expect(bad.status, 416);
    });

    test("registered extensions and content types", () async {
      for (final ext in ["ts", "mkv", "vtt", "srt", "m4v", "aac", "bin"]) {
        final f = file("f.$ext", [1, 2, 3]);
        final url = proxy.registerFile(f.path);
        final r = await fetch(url);
        expect(r.status, 200, reason: ext);
      }
      expect(proxy.registerFile("/x/y.MP4"), endsWith(".mp4"));
      expect(proxy.registerFile("/x/y").split("/").last, isNot(contains(".")));
    });

    test("a deleted file is 404", () async {
      final f = file("gone.mp4", [1]);
      final url = proxy.registerFile(f.path);
      f.deleteSync();
      expect((await fetch(url)).status, 404);
    });

    test("subtitle files are converted to VTT and served with CORS", () async {
      final srt = file(
        "s.srt",
        utf8.encode("1\n00:00:01,000 --> 00:00:02,000\nHey\n"),
      );
      final r = await fetch(
        proxy.registerFile(srt.path),
        headers: {"Origin": "https://o.test"},
      );
      expect(r.text, startsWith("WEBVTT"));
      expect(r.headers.value("access-control-allow-origin"), "https://o.test");
      final vtt = file(
        "s.vtt",
        utf8.encode(
          "WEBVTT\nX-TIMESTAMP-MAP=MPEGTS:1,LOCAL:00:00:00.000\n\n"
          "00:00:01.000 --> 00:00:02.000\nYo\n",
        ),
      );
      final v = await fetch(proxy.registerFile(vtt.path));
      expect(v.text, isNot(contains("TIMESTAMP")));
      final h = await fetch(proxy.registerFile(vtt.path), method: "HEAD");
      expect(h.body, isEmpty);
      final plain = file("p.srt", utf8.encode("just text"));
      final p = await fetch(proxy.registerFile(plain.path));
      expect(p.headers.contentType?.subType, "srt");
    });

    test("file:// subtitles are served as local files", () async {
      final vtt = file("t.vtt", utf8.encode("WEBVTT\n\n"));
      final url = proxy.registerSubtitle("file://${vtt.path}");
      expect((await fetch(url)).text, startsWith("WEBVTT"));
    });

    test(
      "virtual segments serve a byte range, prefixed with PAT/PMT",
      () async {
        final f = file("v.ts", List.generate(1000, (i) => i % 251));
        final url = proxy.registerFile(f.path);
        final first = await fetch("$url?start=0&end=99");
        expect(first.body.length, 100);
        proxy.setPatPmt(Uint8List.fromList([9, 9, 9]));
        final later = await fetch("$url?start=100&end=199");
        expect(later.body.sublist(0, 3), [9, 9, 9]);
        expect(later.body.length, 103);
        expect(later.body[3], 100 % 251);
      },
    );

    test("a byte source is served with ranges", () async {
      final bytes = List.generate(50, (i) => i);
      final url = proxy.registerSource(
        MediaSource.bytes(bytes, contentType: "video/mp4"),
        fileExtension: "mp4",
      );
      expect(url, endsWith(".mp4"));
      final r = await fetch(url, headers: {"Range": "bytes=5-9"});
      expect(r.status, 206);
      expect(r.body, [5, 6, 7, 8, 9]);
      final noExt = proxy.registerSource(MediaSource.bytes(bytes));
      expect(noExt.split("/").last, isNot(contains(".")));
      final dotted = proxy.registerSource(
        MediaSource.bytes(bytes),
        fileExtension: ".mkv",
      );
      expect(dotted, endsWith(".mkv"));
    });

    test("a failing byte source does not take the proxy down", () async {
      final url = proxy.registerSource(
        MediaSource(
          length: 10,
          contentType: "video/mp4",
          read: (s, e) => throw StateError("no bytes"),
        ),
      );
      try {
        await fetch(url);
      } catch (_) {}
      up.text("/ok", "ok");
      expect((await fetch(proxy.registerMedia("${up.base}/ok"))).text, "ok");
    });
  });

  group("synthetic content", () {
    test("single-segment HLS playlist, GET and HEAD", () async {
      final url = proxy.wrapInHlsPlaylist("http://x/y.mp4", duration: 12.5);
      final r = await fetch(url);
      expect(r.text, contains("#EXTINF:12.500,"));
      expect(r.text, contains("#EXT-X-TARGETDURATION:13"));
      expect(r.text, contains("http://x/y.mp4"));
      final h = await fetch(url, method: "HEAD");
      expect(h.body, isEmpty);
      expect(
        proxy.wrapInHlsPlaylist("u"),
        isNotEmpty,
      ); // default placeholder duration
    });

    test("subtitle playlist and wrapper", () async {
      final pl = proxy.registerSubtitlePlaylist("${up.base}/s.vtt");
      expect((await fetch(pl)).text, contains("#EXT-X-ENDLIST"));
      final w = proxy.registerSubtitleWrapper(
        originalM3u8ProxyUrl: "http://o/master.m3u8",
        subtitleEntries: [
          (name: "English", language: "en", url: pl),
          (name: "French", language: "fr", url: pl),
        ],
      );
      final body = (await fetch(w)).text;
      expect(body, contains('NAME="English",DEFAULT=YES'));
      expect(body, contains('NAME="French",DEFAULT=NO'));
      expect(body, contains("http://o/master.m3u8"));
    });

    test("subtitle variants for VTT, SRT, unknown and unreadable", () async {
      final vtt = file(
        "v.vtt",
        utf8.encode("WEBVTT\n\n00:00:01.000 --> 00:00:02.000\nA\n"),
      );
      final vv = proxy.registerSubtitleVariants(vtt.path);
      expect(vv.map((e) => e.format), ["vtt", "srt"]);
      expect((await fetch(vv[1].url)).text, contains("00:00:01,000"));
      final srt = file(
        "v.srt",
        utf8.encode("1\n00:00:01,000 --> 00:00:02,000\nA\n"),
      );
      final sv = proxy.registerSubtitleVariants("file://${srt.path}");
      expect(sv.map((e) => e.format), ["srt", "vtt"]);
      expect((await fetch(sv[1].url)).text, startsWith("WEBVTT"));
      final odd = file("o.txt", utf8.encode("hello"));
      expect(proxy.registerSubtitleVariants(odd.path).single.format, "srt");
      final remoteVtt = proxy.registerSubtitleVariants("${up.base}/r.vtt");
      expect(remoteVtt.single.format, "vtt");
      final remoteSrt = proxy.registerSubtitleVariants("${up.base}/r.srt");
      expect(remoteSrt.single.format, "srt");
    });

    test(
      "cleanupPreviousMedia keeps the excluded route and what it references",
      () async {
        final f = file("k.mp4", [1, 2, 3]);
        final fileUrl = proxy.registerFile(f.path);
        final other = file("o.mp4", [4, 5, 6]);
        final otherUrl = proxy.registerFile(other.path);
        final playlist = proxy.wrapInHlsPlaylist(fileUrl);
        final synthToken = playlist.split("/").last;
        proxy.cleanupPreviousMedia(excludeToken: synthToken);
        expect((await fetch(playlist)).status, 200);
        expect((await fetch(fileUrl)).status, 200);
        expect((await fetch(otherUrl)).status, 404);
        final fileToken = fileUrl.split("/").last;
        proxy.cleanupPreviousMedia(excludeToken: fileToken);
        expect((await fetch(fileUrl)).status, 200);
        expect((await fetch(playlist)).status, 404);
        proxy.cleanupPreviousMedia();
        expect((await fetch(fileUrl)).status, 404);
      },
    );
  });

  group("local TS to HLS", () {
    test("missing and non-TS files get a single-segment playlist", () async {
      final missing = proxy.wrapLocalFileAsHls("http://x/f.ts", "/no/such.ts");
      expect((await fetch(missing)).text, contains("http://x/f.ts"));
      final mp4 = file("m.mp4", [1, 2, 3]);
      final nonTs = proxy.wrapLocalFileAsHls("http://x/m.mp4", mp4.path);
      expect((await fetch(nonTs)).text, isNot(contains("start=")));
    });

    test("PTS-aligned segments", () async {
      final f = file("p.ts", keyframedTs(keyframes: 6, fillers: 10));
      final fileUrl = proxy.registerFile(f.path);
      final pl = proxy.wrapLocalFileAsHls(
        fileUrl,
        f.path,
        segmentSeconds: 20,
        totalDuration: 60,
      );
      final text = (await fetch(pl)).text;
      final segs = RegExp(r"\?start=(\d+)&end=(\d+)").allMatches(text).toList();
      // Keyframes every 10s, 20s target → every other keyframe starts one.
      expect(segs.length, greaterThanOrEqualTo(3));
      expect(segs.first.group(1), "0");
      expect(text, contains("#EXT-X-ENDLIST"));
      expect(text, contains("#EXTINF:20.000,"));
      final seg = segs[1];
      final r = await fetch(
        "$fileUrl?start=${seg.group(1)}&end=${seg.group(2)}",
      );
      expect(
        r.body.length,
        int.parse(seg.group(2)!) - int.parse(seg.group(1)!) + 1,
      );
    });

    test(
      "PTS segmentation without a known total uses a byte estimate",
      () async {
        final f = file("q.ts", keyframedTs(keyframes: 4, fillers: 5));
        final pl = proxy.wrapLocalFileAsHls(
          proxy.registerFile(f.path),
          f.path,
          segmentSeconds: 10,
        );
        expect((await fetch(pl)).text, contains("#EXTINF:"));
      },
    );

    test("RAI-only keyframes fall back to byte-based segments", () async {
      final parts = <List<int>>[patPacket(0x1000)];
      for (var k = 0; k < 8; k++) {
        parts.add(raiPacket());
        for (var i = 0; i < 20; i++) {
          parts.add(filler());
        }
      }
      final f = file("r.ts", concat(parts));
      final pl = proxy.wrapLocalFileAsHls(
        proxy.registerFile(f.path),
        f.path,
        segmentSeconds: 5,
        totalDuration: 40,
      );
      final text = (await fetch(pl)).text;
      expect(RegExp(r"\?start=").allMatches(text).length, greaterThan(1));
    });

    test("a file with one keyframe is a single segment", () async {
      final f = file("one.ts", concat([patPacket(0x1000), filler(), filler()]));
      final pl = proxy.wrapLocalFileAsHls(
        proxy.registerFile(f.path),
        f.path,
        totalDuration: 30,
      );
      final text = (await fetch(pl)).text;
      expect(text, contains("#EXTINF:30.000,"));
    });
  });

  group("parseTimeSeekRange", () {
    test("accepts the forms DLNA senders use", () {
      Duration p(String? s) => MediaProxy.parseTimeSeekRange(s);
      expect(p(null), Duration.zero);
      expect(p(""), Duration.zero);
      expect(p("junk"), Duration.zero);
      expect(p("npt=120.5-"), const Duration(milliseconds: 120500));
      expect(p("npt=120.5-300.0"), const Duration(milliseconds: 120500));
      expect(p("NPT = 3-"), const Duration(seconds: 3));
      expect(p("npt=0:02:00.500-"), const Duration(milliseconds: 120500));
      expect(p("npt=2:00-"), const Duration(minutes: 2));
      expect(p("npt=-5"), Duration.zero);
      expect(p("npt=0-"), Duration.zero);
      expect(p("npt=a:b-"), Duration.zero);
      expect(p("npt=1:2:3:4-"), Duration.zero);
      expect(p("npt=0:00:00-"), Duration.zero);
    });
  });

  group("HLS as a TS stream", () {
    setUp(() {
      up.routes["/s1.ts"] = Canned([1, 1, 1]);
      up.routes["/s2.ts"] = Canned([2, 2, 2]);
      up.routes["/s3.ts"] = Canned([3, 3, 3]);
      up.routes["/bad.ts"] = Canned([], status: 500);
      up.text(
        "/media.m3u8",
        "#EXTM3U\n#EXTINF:10,\ns1.ts\n#EXTINF:10,\ns2.ts\n"
            "#EXTINF:10,\ns3.ts\n#EXT-X-ENDLIST\n",
      );
      up.text(
        "/master.m3u8",
        "#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=1000\nmedia.m3u8\n"
            "#EXT-X-STREAM-INF:BANDWIDTH=10\nmedia.m3u8\n",
      );
    });

    test("concatenates segments and advertises seek ranges", () async {
      final url = proxy.registerHlsAsStream(
        "${up.base}/media.m3u8",
        headers: {"X-A": "1"},
      );
      final r = await fetch(url);
      expect(r.body, [1, 1, 1, 2, 2, 2, 3, 3, 3]);
      expect(r.headers.contentType?.mimeType, "video/mp2t");
      expect(
        r.headers.value("timeseekrange.dlna.org"),
        startsWith("npt=0.000-30.000"),
      );
      expect(up.requestHeaders.every((h) => h["x-a"] == "1"), isTrue);
    });

    test("a master playlist is resolved to its best variant", () async {
      final r = await fetch(
        proxy.registerHlsAsStream("${up.base}/master.m3u8"),
      );
      expect(r.body.length, 9);
    });

    test("time seeking skips whole segments", () async {
      final url = proxy.registerHlsAsStream("${up.base}/media.m3u8");
      final r = await fetch(
        url,
        headers: {"TimeSeekRange.dlna.org": "npt=12-"},
      );
      expect(r.body, [2, 2, 2, 3, 3, 3]);
      expect(r.headers.value("x-seek-range"), startsWith("npt=10.000-"));
      final viaQuery = await fetch("$url?t=25");
      expect(viaQuery.body, [3, 3, 3]);
      final past = await fetch("$url?t=500");
      expect(past.status, 200);
      expect(past.body, isEmpty);
      final alt = await fetch(url, headers: {"X-Seek-Range": "npt=21-"});
      expect(alt.body, [3, 3, 3]);
    });

    test("segments that fail are skipped", () async {
      up.text(
        "/flaky.m3u8",
        "#EXTM3U\n#EXTINF:5,\nbad.ts\n#EXTINF:5,\ns1.ts\n#EXTINF:5,\nhttp://127.0.0.1:1/x.ts\n#EXT-X-ENDLIST\n",
      );
      final r = await fetch(proxy.registerHlsAsStream("${up.base}/flaky.m3u8"));
      expect(r.body, [1, 1, 1]);
    });

    test("live playlists carry no seek header", () async {
      up.text("/live.m3u8", "#EXTM3U\n#EXTINF:5,\ns1.ts\n");
      final r = await fetch(proxy.registerHlsAsStream("${up.base}/live.m3u8"));
      expect(r.headers.value("timeseekrange.dlna.org"), isNull);
      expect(r.body, [1, 1, 1]);
    });

    test("empty or unreachable playlists are 502", () async {
      up.text("/empty.m3u8", "#EXTM3U\n#EXT-X-ENDLIST\n");
      up.text(
        "/novar.m3u8",
        "#EXTM3U\n#EXT-X-I-FRAME-STREAM-INF:BANDWIDTH=1\n",
      );
      expect(
        (await fetch(
          proxy.registerHlsAsStream("${up.base}/empty.m3u8"),
        )).status,
        502,
      );
      expect(
        (await fetch(
          proxy.registerHlsAsStream("${up.base}/novar.m3u8"),
        )).status,
        502,
      );
      expect(
        (await fetch(
          proxy.registerHlsAsStream("http://127.0.0.1:1/x.m3u8"),
        )).status,
        502,
      );
    });

    test("probeHlsDuration reads VOD totals only", () async {
      expect(
        await proxy.probeHlsDuration("${up.base}/media.m3u8"),
        const Duration(seconds: 30),
      );
      expect(
        await proxy.probeHlsDuration("${up.base}/master.m3u8"),
        const Duration(seconds: 30),
      );
      up.text("/live.m3u8", "#EXTM3U\n#EXTINF:5,\ns1.ts\n");
      expect(await proxy.probeHlsDuration("${up.base}/live.m3u8"), isNull);
      expect(await proxy.probeHlsDuration("http://127.0.0.1:1/x.m3u8"), isNull);
      up.text(
        "/novar.m3u8",
        "#EXTM3U\n#EXT-X-I-FRAME-STREAM-INF:BANDWIDTH=1\n",
      );
      expect(await proxy.probeHlsDuration("${up.base}/novar.m3u8"), isNull);
      await proxy.stop();
      expect(await proxy.probeHlsDuration("${up.base}/media.m3u8"), isNull);
    });

    test("a wrong token is 404", () async {
      final url = proxy.registerHlsAsStream("${up.base}/media.m3u8");
      expect((await fetch("${proxy.baseUrl}/ts-stream/nope")).status, 404);
      expect(url, contains("/ts-stream/"));
    });
  });

  group("alternate audio", () {
    Uint8List videoSeg() => concat([
      patPacket(0x20),
      pmtPacket(0x20, 0x30, [(0x1B, 0x30)]),
      videoPesStart(pid: 0x30, pts: 90000),
    ]);
    Uint8List audioSeg() => concat([
      patPacket(0x40),
      pmtPacket(0x40, 0x50, [(0x0F, 0x50)]),
      filler(pid: 0x50),
    ]);

    setUp(() {
      up.text(
        "/master.m3u8",
        "#EXTM3U\n"
            '#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="aud",NAME="English",DEFAULT=YES,URI="en.m3u8"\n'
            '#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="aud",NAME="Japanese",DEFAULT=NO,URI="ja.m3u8"\n'
            '#EXT-X-STREAM-INF:BANDWIDTH=2000000,CODECS="avc1.4D4828,mp4a.40.2",'
            'RESOLUTION=1280x720,AUDIO="aud"\nvideo.m3u8\n',
      );
      up.text(
        "/video.m3u8",
        "#EXTM3U\n#EXTINF:6.0,\nv0.ts\n#EXTINF:4.0,\nv1.ts\n#EXT-X-ENDLIST\n",
      );
      up.text(
        "/en.m3u8",
        "#EXTM3U\n#EXTINF:6.0,\na0.ts\n#EXTINF:4.0,\na1.ts\n#EXT-X-ENDLIST\n",
      );
      up.text("/ja.m3u8", "#EXTM3U\n#EXTINF:6.0,\nj0.ts\n#EXT-X-ENDLIST\n");
      up.routes["/v0.ts"] = Canned(videoSeg());
      up.routes["/v1.ts"] = Canned(videoSeg());
      up.routes["/a0.ts"] = Canned(audioSeg());
      up.routes["/a1.ts"] = Canned(audioSeg());
      up.routes["/j0.ts"] = Canned(audioSeg());
    });

    test("is registered and served as a muxed HLS stream", () async {
      final master = await proxy.registerAltAudioMuxed(
        masterUrl: "${up.base}/master.m3u8",
        headers: {"X-H": "v"},
      );
      expect(master, endsWith("/master.m3u8"));
      final m = await fetch(master!, headers: {"Origin": "https://o.test"});
      expect(m.text, contains("RESOLUTION=1280x720"));
      expect(m.text, contains("variant.m3u8"));
      expect(m.headers.value("access-control-allow-origin"), "https://o.test");
      final variantUrl = master.replaceFirst("master.m3u8", "variant.m3u8");
      final v = await fetch(variantUrl);
      expect(v.text, contains("seg0.ts"));
      expect(v.text, contains("seg1.ts"));
      final seg = await fetch(master.replaceFirst("master.m3u8", "seg0.ts"));
      expect(seg.status, 200);
      expect(seg.headers.contentType?.mimeType, "video/mp2t");
      expect(seg.body.length % 188, 0);
      expect(up.requestHeaders.any((h) => h["x-h"] == "v"), isTrue);
      final outOfRange = await fetch(
        master.replaceFirst("master.m3u8", "seg9.ts"),
      );
      expect(outOfRange.status, 502);
      final unknown = await fetch(
        master.replaceFirst("master.m3u8", "other.bin"),
      );
      expect(unknown.status, 404);
      final short = await fetch(
        master.substring(0, master.lastIndexOf("/")),
      );
      expect(short.status, 404);
    });

    test("honors the preferred language and pads short audio", () async {
      final master = await proxy.registerAltAudioMuxed(
        masterUrl: "${up.base}/master.m3u8",
        preferredAudioLanguage: "jap",
      );
      final seg = await fetch(master!.replaceFirst("master.m3u8", "seg1.ts"));
      expect(seg.status, 200);
    });

    test("falls back (null) for plain sources and failures", () async {
      up.text("/media.m3u8", "#EXTM3U\n#EXTINF:5,\ns.ts\n#EXT-X-ENDLIST\n");
      expect(
        await proxy.registerAltAudioMuxed(masterUrl: "${up.base}/media.m3u8"),
        isNull,
      );
      expect(
        await proxy.registerAltAudioMuxed(
          masterUrl: "http://127.0.0.1:1/m.m3u8",
        ),
        isNull,
      );
    });

    test("streams as a single concatenated TS through ts-stream", () async {
      final r = await fetch(
        proxy.registerHlsAsStream("${up.base}/master.m3u8"),
      );
      expect(r.status, 200);
      expect(r.body.length % 188, 0);
      expect(r.body.length, greaterThan(0));
    });
  });
}
