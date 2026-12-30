import "dart:convert";
import "dart:io";

import "package:amped_plex/amped_plex.dart";
import "package:test/test.dart";

void main() {
  test("the user a token signs in as is known", () async {
    final http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => http.close(force: true));
    http.listen((request) {
      final known =
          request.uri.path == "/api/v2/user" &&
          request.headers.value("X-Plex-Token") == "t";
      request.response
        ..statusCode = known ? HttpStatus.ok : HttpStatus.unauthorized
        ..write(jsonEncode(known ? {"username": "sam", "title": "Sam"} : {}))
        ..close();
    });
    final plex = PlexSignIn(api: "http://127.0.0.1:${http.port}");
    addTearDown(plex.close);
    expect(await plex.userName("t"), "Sam");
    await expectLater(plex.userName("other"), throwsA(isA<PlexException>()));
  });
}
