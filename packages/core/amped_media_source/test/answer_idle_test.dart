import "dart:async";
import "dart:io";

import "package:amped_media_source/amped_media_source.dart";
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
    "the refresh of a sign-in": () =>
        PkceSignIn(
          authorizeUrl: Uri.parse(address()),
          tokenUrl: Uri.parse(address()),
          clientId: "id",
          clientSecret: "s",
        ).refresh(
          OAuthTokens(
            accessToken: "a",
            refreshToken: "r",
            expires: DateTime.now(),
          ),
        ),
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

  test("a refusal that breaks off is still a refusal", () async {
    final body = StreamController<List<int>>();
    addTearDown(body.close);
    body.add("Go away".codeUnits);
    expect(await readServerMessage(body.stream), "Go away");
  });

  test("an answer may take long as long as it goes on", () async {
    Stream<List<int>> slow() async* {
      for (var i = 0; i < 6; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 40));
        yield "$i".codeUnits;
      }
    }

    expect(await answerText(slow()), "012345");
  });
}
