import "dart:io";

import "package:amped_downloads/amped_downloads.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late HttpServer server;
  late Directory temp;
  final body = List<int>.generate(100, (i) => i);
  final seen = <String?>[];

  Uri url(String path) => Uri.parse("http://127.0.0.1:${server.port}$path");

  setUp(() async {
    seen.clear();
    temp = Directory.systemTemp.createTempSync("amped_dl");
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final response = request.response;
      if (request.uri.path == "/missing") {
        response.statusCode = 404;
      } else if (request.uri.path == "/ranged") {
        final range = request.headers.value(HttpHeaders.rangeHeader);
        seen.add(range);
        if (range != null) {
          final from = int.parse(range.substring(6, range.length - 1));
          response
            ..statusCode = HttpStatus.partialContent
            ..contentLength = body.length - from
            ..add(body.sublist(from));
        } else {
          response
            ..contentLength = body.length
            ..add(body);
        }
      } else {
        // No length: sent in chunks.
        response.add(body);
      }
      await response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
    temp.deleteSync(recursive: true);
  });

  test("a file is saved with its progress reported", () async {
    final target = File("${temp.path}/a.bin");
    final progress = <(int, int?)>[];
    final size = await HttpDownloader().fetch(
      url("/ranged"),
      target,
      onProgress: (received, total) => progress.add((received, total)),
      isCancelled: () => false,
    );
    expect(size, 100);
    expect(target.readAsBytesSync(), body);
    expect(progress.last, (100, 100));
  });

  test("a partial file is continued where the server allows", () async {
    final target = File("${temp.path}/a.bin")
      ..writeAsBytesSync(body.sublist(0, 40));
    final size = await HttpDownloader().fetch(
      url("/ranged"),
      target,
      onProgress: (received, total) {},
      isCancelled: () => false,
    );
    expect(seen.single, "bytes=40-");
    expect(size, 100);
    expect(target.readAsBytesSync(), body);
  });

  test("a server that ignores the range starts over", () async {
    final target = File("${temp.path}/a.bin")..writeAsBytesSync([9, 9, 9]);
    final size = await HttpDownloader().fetch(
      url("/plain"),
      target,
      onProgress: (received, total) {},
      isCancelled: () => false,
    );
    expect(size, 100);
    expect(target.readAsBytesSync(), body);
  });

  test("an error status fails the download", () async {
    await expectLater(
      HttpDownloader().fetch(
        url("/missing"),
        File("${temp.path}/a.bin"),
        onProgress: (received, total) {},
        isCancelled: () => false,
      ),
      throwsA(isA<HttpException>()),
    );
  });

  test("a cancelled download stops", () async {
    await expectLater(
      HttpDownloader().fetch(
        url("/ranged"),
        File("${temp.path}/a.bin"),
        onProgress: (received, total) {},
        isCancelled: () => true,
      ),
      throwsA(isA<DownloadCancelled>()),
    );
    expect(const DownloadCancelled().toString(), "DownloadCancelled");
  });
}
