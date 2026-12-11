import "dart:io";

import "package:amped_media_source/amped_media_source.dart";
import "package:amped_soundcloud/amped_soundcloud.dart";
import "package:test/test.dart";

/// What the fake SoundCloud answers to one request.
class _Answer {
  const _Answer(this.status, [this.body = "{}", this.location]);

  final int status;
  final String body;
  final String? location;
}

/// A SoundCloud whose token and resolve answers a test chooses.
class _FakeSoundCloud {
  _Answer token = const _Answer(
    200,
    '{"access_token": "tok", "expires_in": 3600}',
  );
  _Answer resolve = const _Answer(200, '{"urn": "soundcloud:users:1"}');
  late final HttpServer _http;

  String get address => "http://127.0.0.1:${_http.port}";

  Future<void> start() async {
    _http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _http.listen((request) async {
      final answer = request.uri.path == "/oauth/token"
          ? token
          : request.uri.path == "/resolve"
          ? resolve
          : const _Answer(404);
      request.response.statusCode = answer.status;
      final location = answer.location;
      if (location != null) {
        request.response.headers.set(HttpHeaders.locationHeader, location);
      }
      request.response.write(answer.body);
      await request.response.close();
    });
  }

  Future<void> stop() => _http.close(force: true);

  SoundCloudClient client() => SoundCloudClient(
    profile: "artist",
    clientId: "id",
    clientSecret: "secret",
    apiBase: address,
    authBase: address,
  );
}

void main() {
  late _FakeSoundCloud soundCloud;

  setUp(() async {
    soundCloud = _FakeSoundCloud();
    await soundCloud.start();
  });
  tearDown(() => soundCloud.stop());

  Future<void> expectProblem(
    Future<Object?> call,
    SourceProblem problem, {
    String? subject = "SoundCloud",
    bool auth = false,
  }) => expectLater(
    call,
    throwsA(
      isA<SourceException>()
          .having((e) => e is RemoteAuthException, "is an auth failure", auth)
          .having(
            (e) => e.failure,
            "failure",
            SourceFailure.problem(
              problem,
              subject: subject,
            ),
          ),
    ),
  );

  test("a profile is resolved to its user", () async {
    expect(await soundCloud.client().user(), "soundcloud:users:1");
  });

  group("a refused sign-in", () {
    test("says the client id or secret was refused", () async {
      soundCloud.token = const _Answer(401);

      await expectProblem(
        soundCloud.client().user(),
        SourceProblem.refusedCredentials,
        auth: true,
      );
    });

    test("says the answer had no access token", () async {
      soundCloud.token = const _Answer(200, '{"token_type": "bearer"}');

      await expectProblem(
        soundCloud.client().user(),
        SourceProblem.noAccessToken,
      );
    });

    test("is refused again when the API refuses the token", () async {
      soundCloud.resolve = const _Answer(403);

      await expectProblem(
        soundCloud.client().user(),
        SourceProblem.signInRefused,
        auth: true,
      );
    });
  });

  group("a failed request", () {
    test("says what is not on SoundCloud", () async {
      soundCloud.resolve = const _Answer(404);

      await expectProblem(soundCloud.client().user(), SourceProblem.notFound);
    });

    test("says the rate limit was reached", () async {
      soundCloud.resolve = const _Answer(429);

      await expectProblem(
        soundCloud.client().user(),
        SourceProblem.rateLimited,
      );
    });

    test("says the status of any other refusal", () async {
      soundCloud.resolve = const _Answer(500);

      await expectLater(
        soundCloud.client().user(),
        throwsA(
          isA<SoundCloudException>().having(
            (e) => e.failure,
            "failure",
            const SourceFailure.problem(
              SourceProblem.serverAnswered,
              status: 500,
            ),
          ),
        ),
      );
    });

    test(
      "says it is not the SoundCloud API when the answer is not JSON",
      () async {
        soundCloud.resolve = const _Answer(200, "<html>Welcome</html>");

        await expectProblem(
          soundCloud.client().user(),
          SourceProblem.notAServer,
        );
      },
    );

    test("says the address is not a profile when it names no user", () async {
      soundCloud.resolve = const _Answer(200, "{}");

      await expectProblem(
        soundCloud.client().user(),
        SourceProblem.notAProfile,
        subject: null,
      );
    });
  });

  group("a redirect", () {
    test("to another host is refused", () async {
      soundCloud.resolve = const _Answer(302, "", "http://example.invalid/x");

      await expectProblem(
        soundCloud.client().user(),
        SourceProblem.unexpectedRedirect,
        subject: null,
      );
    });

    test("that never ends is stopped", () async {
      soundCloud.resolve = const _Answer(302, "", "/resolve");

      await expectProblem(
        soundCloud.client().user(),
        SourceProblem.tooManyRedirects,
        subject: null,
      );
    });
  });

  test("the English of each failure names SoundCloud", () async {
    soundCloud.resolve = const _Answer(404);

    await expectLater(
      soundCloud.client().user(),
      throwsA(
        isA<SoundCloudException>().having(
          (e) => e.message,
          "message",
          "Not found on SoundCloud.",
        ),
      ),
    );
  });
}
