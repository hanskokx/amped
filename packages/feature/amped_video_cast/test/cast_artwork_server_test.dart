import "dart:io";
import "dart:typed_data";

import "package:amped_video_cast/src/services/video_cast.dart";
import "package:flutter_test/flutter_test.dart";

Future<(int, List<int>, String?)> _get(
  String url, {
  String method = "GET",
}) async {
  final client = HttpClient();
  try {
    final request = await client.openUrl(method, Uri.parse(url));
    final response = await request.close();
    final body = await response.expand((chunk) => chunk).toList();
    return (response.statusCode, body, response.headers.contentType?.mimeType);
  } finally {
    client.close(force: true);
  }
}

void main() {
  late CastArtworkServer server;

  setUp(() => server = CastArtworkServer());
  tearDown(() => server.close());

  final png = Uint8List.fromList([0x89, 0x50, 0x4e, 0x47, 1, 2, 3]);
  final jpeg = Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3]);

  Future<String> serve(Uint8List bytes) async {
    final url = await server.serve(bytes, deviceAddress: "127.0.0.1");
    return url!;
  }

  test("serves a picture to the device, with the type it has", () async {
    final pngUrl = await serve(png);
    final jpegUrl = await serve(jpeg);

    final (pngStatus, pngBody, pngType) = await _get(pngUrl);
    expect(pngStatus, 200);
    expect(pngBody, png);
    expect(pngType, "image/png");

    final (_, jpegBody, jpegType) = await _get(jpegUrl);
    expect(jpegBody, jpeg);
    expect(jpegType, "image/jpeg");
  });

  test("a HEAD request gets the headers and no picture", () async {
    final (status, body, type) = await _get(await serve(png), method: "HEAD");

    expect(status, 200);
    expect(body, isEmpty);
    expect(type, "image/png");
  });

  test("an address nobody was given is not found", () async {
    final url = Uri.parse(await serve(png));
    final (status, _, _) = await _get(url.replace(path: "/nothing").toString());

    expect(status, 404);
  });

  test("only the latest few pictures are kept", () async {
    final first = await serve(png);
    for (var i = 0; i < 5; i++) {
      await serve(jpeg);
    }

    final (status, _, _) = await _get(first);
    expect(status, 404);
  });

  test("closing stops the server", () async {
    final url = await serve(png);
    await server.close();

    await expectLater(_get(url), throwsA(isA<SocketException>()));
  });
}
