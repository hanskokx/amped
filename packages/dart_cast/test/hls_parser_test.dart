import "package:dart_cast/dart_cast.dart";
import "package:test/test.dart";

void main() {
  const base = "https://cdn.example.com/video/index.m3u8";
  const proxy = "http://192.168.1.5:8234";

  group("telling a master playlist from a media playlist", () {
    test("a master lists variant streams", () {
      expect(
        HlsParser.isMasterPlaylist(
          "#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=1\nlow.m3u8\n",
        ),
        isTrue,
      );
    });

    test("one with only I-frame streams is a master too", () {
      expect(
        HlsParser.isMasterPlaylist('#EXT-X-I-FRAME-STREAM-INF:URI="a"\n'),
        isTrue,
      );
    });

    test("a media playlist lists segments", () {
      expect(
        HlsParser.isMasterPlaylist("#EXTM3U\n#EXTINF:4,\nseg.ts\n"),
        isFalse,
      );
    });
  });

  group("resolving a URL against the playlist's", () {
    test("keeps an absolute URL", () {
      expect(
        HlsParser.resolveUrl("http://other.example/a.ts", base),
        "http://other.example/a.ts",
      );
    });

    test("takes the scheme for a protocol-relative one", () {
      expect(
        HlsParser.resolveUrl("//other.example/a.ts", base),
        "https://other.example/a.ts",
      );
    });

    test("puts an absolute path on the host, with its port", () {
      expect(
        HlsParser.resolveUrl("/a/b.ts", "http://host.example:8080/x/y.m3u8"),
        "http://host.example:8080/a/b.ts",
      );
    });

    test("resolves a relative path against the directory", () {
      expect(
        HlsParser.resolveUrl("seg1.ts", base),
        "https://cdn.example.com/video/seg1.ts",
      );
      expect(
        HlsParser.resolveUrl("../other/seg1.ts", base),
        "https://cdn.example.com/other/seg1.ts",
      );
    });
  });

  group("rewriting a playlist to go through the proxy", () {
    String proxied(String url) =>
        "$proxy/stream/tok?url=${Uri.encodeComponent(url)}";

    test("sends variants through the proxy by their plain URL", () {
      const master =
          "#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=800000\nlow/index.m3u8\n";

      final out = HlsParser.rewritePlaylist(master, base, proxy, "tok");

      expect(
        out,
        "#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=800000\n"
        "${proxied("https://cdn.example.com/video/low/index.m3u8")}\n",
      );
    });

    test("gives segments a path that ends in .ts, numbered from 1", () {
      const media =
          "#EXTM3U\n#EXTINF:4,\na.jpg\n#EXTINF:4,\nb.jpg\n#EXT-X-ENDLIST";

      final out = HlsParser.rewritePlaylist(
        media,
        base,
        proxy,
        "tok",
      ).split("\n");

      expect(
        out[2],
        "$proxy/stream/tok/seg1.ts"
        "?url=${Uri.encodeComponent("https://cdn.example.com/video/a.jpg")}",
      );
      expect(out[4], startsWith("$proxy/stream/tok/seg2.ts?url="));
      expect(out.last, "#EXT-X-ENDLIST");
    });

    test("leaves a byte range between the duration and the segment", () {
      const media = "#EXTINF:4,\n#EXT-X-BYTERANGE:100@0\nbig.ts\n";

      final out = HlsParser.rewritePlaylist(
        media,
        base,
        proxy,
        "tok",
      ).split("\n");

      expect(out[1], "#EXT-X-BYTERANGE:100@0");
      expect(out[2], startsWith("$proxy/stream/tok/seg1.ts?url="));
    });

    test("rewrites the URI of a key and keeps its other attributes", () {
      const media = '#EXT-X-KEY:METHOD=AES-128,URI="keys/k.bin",IV=0x1\n';

      final out = HlsParser.rewritePlaylist(media, base, proxy, "tok");

      final key = proxied("https://cdn.example.com/video/keys/k.bin");
      expect(out, '#EXT-X-KEY:METHOD=AES-128,URI="$key",IV=0x1\n');
    });

    test("leaves a tag with no URI as it is", () {
      const line = '#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="a",NAME="English"';

      expect(HlsParser.rewritePlaylist(line, base, proxy, "tok"), line);
    });

    test("passes empty lines and other tags through", () {
      const media = "#EXTM3U\n\n#EXT-X-VERSION:3\n#EXT-X-TARGETDURATION:4\n";

      expect(HlsParser.rewritePlaylist(media, base, proxy, "tok"), media);
    });
  });

  group("listing the segments", () {
    const media =
        "#EXTM3U\n#EXTINF:4.5,first\na.ts\n#EXT-X-BYTERANGE:10@0\n"
        "#EXTINF:3,\n/abs/b.ts\n#EXTINF:oops,\nc.ts\n";

    test("gives their URLs resolved against the playlist", () {
      expect(HlsParser.extractSegmentUrls(media, base), [
        "https://cdn.example.com/video/a.ts",
        "https://cdn.example.com/abs/b.ts",
        "https://cdn.example.com/video/c.ts",
      ]);
    });

    test("gives their declared durations, 0 for one that cannot be read", () {
      final segments = HlsParser.extractSegments(media, base);

      expect(segments.map((s) => s.duration), [4.5, 3.0, 0.0]);
      expect(
        segments.map((s) => s.url),
        HlsParser.extractSegmentUrls(media, base),
      );
    });

    test("gives none for a master playlist", () {
      expect(
        HlsParser.extractSegmentUrls(
          "#EXT-X-STREAM-INF:BANDWIDTH=1\nlow.m3u8\n",
          base,
        ),
        isEmpty,
      );
    });
  });
}
