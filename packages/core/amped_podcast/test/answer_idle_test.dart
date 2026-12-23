import "dart:async";
import "dart:io";

import "package:amped_media_source/amped_media_source.dart";
import "package:amped_podcast/amped_podcast.dart";
import "package:test/test.dart";

void main() {
  late HttpServer server;
  String address() => "http://127.0.0.1:${server.port}";

  setUp(() async {
    final before = answerIdle;
    answerIdle = const Duration(milliseconds: 100);
    addTearDown(() => answerIdle = before);
    // It begins an answer and never ends it, as when the network changes.
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      request.response.write("{");
      unawaited(request.response.flush());
    });
    addTearDown(() => server.close(force: true));
  });

  for (final MapEntry(key: name, value: ask) in {
    "a feed": () => RssClient(feed: address()).podcast(),
    "a request to a server": () =>
        sendJson("POST", Uri.parse(address()), const {}),
  }.entries) {
    test("$name gives up on an answer that breaks off", () async {
      await expectLater(
        ask(),
        throwsA(
          isA<SourceException>().having(
            (error) => error.failure.problem,
            "problem",
            SourceProblem.noAnswer,
          ),
        ),
      );
    });
  }
}
