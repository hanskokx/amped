import "dart:convert";
import "dart:io";

import "package:amped_library/amped_library.dart";
import "package:flutter_test/flutter_test.dart";

class _Share implements RemoteFileSystem {
  _Share(this.content);

  final String content;
  int closed = 0;

  @override
  Future<List<RemoteEntry>> list(String path) async => const [];

  @override
  Future<void> download(
    String path,
    File destination, {
    void Function(int received, int? total)? onProgress,
  }) async => throw StateError("a stream is not a download");

  @override
  Future<int> size(String path) async {
    if (path != "/s/movie.mp4") throw const RemoteFileException("Not found");
    return content.length;
  }

  @override
  Stream<List<int>> openRead(String path, int start, [int? end]) async* {
    yield utf8.encode(content.substring(start, end));
  }

  @override
  Future<void> close() async => closed++;
}

void main() {
  test("reads Range headers", () {
    const size = 100;
    expect(RemoteStreamServer.parseRange(null, size), isNull);
    expect(RemoteStreamServer.parseRange("bytes=0-9", size), (0, 10));
    expect(RemoteStreamServer.parseRange("bytes=90-", size), (90, 100));
    expect(RemoteStreamServer.parseRange("bytes=-10", size), (90, 100));
    expect(RemoteStreamServer.parseRange("bytes=95-500", size), (95, 100));
    expect(RemoteStreamServer.parseRange("bytes=100-", size), isNull);
    expect(RemoteStreamServer.parseRange("bytes=5-2", size), isNull);
    expect(RemoteStreamServer.parseRange("bytes=0-1,5-6", size), isNull);
  });

  group("on a share", () {
    late _Share share;
    late RemoteFiles remote;

    setUp(() {
      share = _Share("0123456789");
      remote = RemoteFiles(
        factories: {
          for (final scheme in RemoteScheme.values)
            scheme: (location) async => share,
        },
      );
    });

    tearDown(() => remote.dispose());

    Future<(int, Map<String, String>, String)> get(
      String url, {
      String? range,
      String method = "GET",
    }) async {
      final client = HttpClient();
      try {
        final request = await client.openUrl(method, Uri.parse(url));
        if (range != null) request.headers.set("Range", range);
        final response = await request.close();
        final body = await utf8.decodeStream(response);
        final headers = <String, String>{};
        response.headers.forEach(
          (name, values) => headers[name] = values.first,
        );
        return (response.statusCode, headers, body);
      } finally {
        client.close(force: true);
      }
    }

    test("serves a file whole, and in ranges", () async {
      final url = await remote.stream("smb://nas/s/movie.mp4");
      expect(url, startsWith("http://127.0.0.1:"));
      expect(url, endsWith("/movie.mp4"));

      final whole = await get(url);
      expect(whole.$1, 200);
      expect(whole.$2["accept-ranges"], "bytes");
      expect(whole.$3, "0123456789");

      final part = await get(url, range: "bytes=2-5");
      expect(part.$1, 206);
      expect(part.$2["content-range"], "bytes 2-5/10");
      expect(part.$3, "2345");

      final tail = await get(url, range: "bytes=-3");
      expect(tail.$3, "789");

      final head = await get(url, method: "HEAD");
      expect(head.$1, 200);
      expect(head.$2["content-length"], "10");
      expect(head.$3, isEmpty);
    });

    test("turns down a range past the end and unknown files", () async {
      final url = await remote.stream("smb://nas/s/movie.mp4");
      final past = await get(url, range: "bytes=10-");
      expect(past.$1, 416);
      expect(past.$2["content-range"], "bytes */10");
      final other = await get(
        url.replaceFirst(RegExp(r"/\d+/"), "/999/"),
      );
      expect(other.$1, 404);
    });

    test("told not to ask, does not ask when it connects again", () async {
      var refusing = false;
      var prompts = 0;
      final strict = RemoteFiles(
        prompt: (_) async {
          prompts++;
          return null;
        },
        factories: {
          RemoteScheme.smb: (_) async => refusing
              ? throw const RemoteAuthException("A login is needed")
              : share,
        },
      );
      addTearDown(strict.dispose);
      final url = await strict.stream("smb://nas/s/movie.mp4", ask: false);
      // The first request uses the connection made to read the size.
      expect((await get(url)).$3, "0123456789");

      refusing = true;
      // The next one has to connect again, or finds the kept connection.
      await get(url);
      await get(url);

      expect(prompts, 0);
    });

    test("a file that is not there can't be streamed", () async {
      await expectLater(
        remote.stream("smb://nas/s/missing.mp4"),
        throwsA(isA<RemoteFileException>()),
      );
    });
  });
}
