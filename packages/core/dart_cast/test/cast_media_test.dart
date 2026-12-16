import "package:dart_cast/dart_cast.dart";
import "package:test/test.dart";

void main() {
  group("media to cast", () {
    test("a URL is not a local file and keeps its headers", () {
      const media = CastMedia(
        url: "https://example.com/a.mp4",
        type: CastMediaType.mp4,
        httpHeaders: {"X-Token": "t"},
      );

      expect(media.isLocalFile, isFalse);
      expect(media.httpHeaders, {"X-Token": "t"});
      expect(media.source, isNull);
    });

    test("a file is local, its path standing in for the URL", () {
      const media = CastMedia.file(
        filePath: "/music/a.flac",
        type: CastMediaType.mp4,
        contentType: "audio/flac",
      );

      expect(media.isLocalFile, isTrue);
      expect(media.url, "/music/a.flac");
      expect(media.httpHeaders, isEmpty);
    });

    test("carries the content type given, so a track goes out as audio", () {
      const url = CastMedia(
        url: "https://example.com/a",
        type: CastMediaType.mp4,
        contentType: "audio/mpeg",
      );
      const file = CastMedia.file(
        filePath: "/a",
        type: CastMediaType.mp4,
        contentType: "audio/flac",
      );

      expect(url.contentType, "audio/mpeg");
      expect(file.contentType, "audio/flac");
    });

    test("has no content type unless one is given", () {
      const media = CastMedia(url: "u", type: CastMediaType.hls);

      expect(media.contentType, isNull);
      expect(media.subtitles, isEmpty);
    });
  });
}
