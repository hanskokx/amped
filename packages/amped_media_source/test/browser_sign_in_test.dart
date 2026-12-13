import "dart:convert";
import "dart:io";

import "package:amped_media_source/amped_media_source.dart";
import "package:test/test.dart";

/// A token endpoint that answers [status] with [body], and remembers the
/// forms it was sent.
class _TokenServer {
  _TokenServer(this.status, this.body);

  int status;
  String body;
  final forms = <Map<String, String>>[];
  late final HttpServer http;

  Uri get url => Uri.parse("http://127.0.0.1:${http.port}/token");

  Future<void> start() async {
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) async {
      final text = await utf8.decoder.bind(request).join();
      forms.add(Uri.splitQueryString(text));
      request.response
        ..statusCode = status
        ..write(body);
      await request.response.close();
    });
  }
}

Future<int> _freePort() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final port = server.port;
  await server.close(force: true);
  return port;
}

Future<String> _get(Uri url) async {
  final client = HttpClient();
  try {
    final response = await (await client.getUrl(url)).close();
    return await response.transform(utf8.decoder).join();
  } finally {
    client.close(force: true);
  }
}

void main() {
  late _TokenServer token;

  setUp(() async {
    token = _TokenServer(
      200,
      '{"access_token": "a", "refresh_token": "r", "expires_in": 600}',
    );
    await token.start();
  });
  tearDown(() => token.http.close(force: true));

  Future<PkceSignIn> signIn({Duration? timeout, String? scope}) async =>
      PkceSignIn(
        authorizeUrl: Uri.parse("http://127.0.0.1:1/authorize?extra=1"),
        tokenUrl: token.url,
        clientId: "cid",
        clientSecret: "sec",
        port: await _freePort(),
        scope: scope,
        timeout: timeout ?? const Duration(seconds: 5),
      );

  group("tokens", () {
    test("come from an answer, keeping an older refresh token", () {
      final now = DateTime.utc(2030);
      final fresh = OAuthTokens.fromResponse(const {
        "access_token": "a",
        "refresh_token": "r",
        "expires_in": 60,
      }, now: now);
      expect(fresh.expires, now.add(const Duration(seconds: 60)));
      expect(fresh.refreshToken, "r");
      final kept = OAuthTokens.fromResponse(
        const {"access_token": "b"},
        now: now,
        previousRefreshToken: "old",
      );
      expect(kept.refreshToken, "old");
      expect(kept.expires, now.add(const Duration(hours: 1)));
      expect(
        () => OAuthTokens.fromResponse(const {"access_token": ""}),
        throwsA(isA<BrowserSignInException>()),
      );
    });

    test("round-trip through JSON and know when they are expiring", () {
      final tokens = OAuthTokens(
        accessToken: "a",
        refreshToken: "r",
        expires: DateTime.utc(2100),
      );
      final back = OAuthTokens.fromJson(
        jsonDecode(jsonEncode(tokens.toJson())) as Map<String, dynamic>,
      );
      expect(back.accessToken, "a");
      expect(back.refreshToken, "r");
      expect(back.expires, tokens.expires);
      expect(back.isExpired, isFalse);
      expect(
        OAuthTokens(
          accessToken: "a",
          expires: DateTime.now().add(const Duration(seconds: 30)),
        ).isExpired,
        isTrue,
      );
    });
  });

  group("pollSignIn", () {
    test("returns the first answer", () async {
      var calls = 0;
      final result = await pollSignIn<String>(
        () async => ++calls < 3 ? null : "done",
        interval: const Duration(milliseconds: 1),
      );
      expect(result, "done");
      expect(calls, 3);
    });

    test("gives up after its timeout", () async {
      await expectLater(
        pollSignIn<String>(
          () async => null,
          interval: const Duration(milliseconds: 1),
          timeout: const Duration(milliseconds: 20),
        ),
        throwsA(
          isA<BrowserSignInException>().having(
            (e) => e.failure.problem,
            "problem",
            SourceProblem.signInTookTooLong,
          ),
        ),
      );
    });
  });

  group("PkceSignIn", () {
    test("the challenge is the S256 of the verifier", () {
      // The example of RFC 7636.
      expect(
        PkceSignIn.challengeOf("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"),
        "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM",
      );
    });

    test(
      "signs in through the browser and trades the code for tokens",
      () async {
        final pkce = await signIn(scope: "read");
        late Uri opened;
        final tokens = await pkce.signIn((url) async {
          opened = url;
          final query = url.queryParameters;
          expect(query["extra"], "1");
          expect(query["client_id"], "cid");
          expect(query["scope"], "read");
          expect(query["code_challenge_method"], "S256");
          expect(query["redirect_uri"], pkce.redirectUri.toString());
          expect(
            await _get(Uri.parse("http://127.0.0.1:${pkce.port}/other")),
            isEmpty,
          );
          final page = await _get(
            pkce.redirectUri.replace(
              queryParameters: {"code": "the-code", "state": query["state"]},
            ),
          );
          expect(page, contains("Signed in"));
        });
        expect(opened.queryParameters["response_type"], "code");
        expect(tokens.accessToken, "a");
        expect(tokens.refreshToken, "r");
        final form = token.forms.single;
        expect(form["grant_type"], "authorization_code");
        expect(form["code"], "the-code");
        expect(form["client_secret"], "sec");
        expect(
          PkceSignIn.challengeOf(form["code_verifier"]!),
          opened.queryParameters["code_challenge"],
        );
      },
    );

    test("refuses an answer that does not match the request", () async {
      final pkce = await signIn();
      await expectLater(
        pkce.signIn((url) async {
          final page = await _get(
            pkce.redirectUri.replace(
              queryParameters: {"code": "c", "state": "forged"},
            ),
          );
          expect(page, contains("Could not sign in"));
        }),
        throwsA(
          isA<BrowserSignInException>().having(
            (e) => e.message,
            "message",
            contains("did not match"),
          ),
        ),
      );
      expect(token.forms, isEmpty);
    });

    test("reports a refusal by the user and a missing code", () async {
      for (final extra in [
        {"error": "access_denied"},
        <String, String>{},
      ]) {
        final pkce = await signIn();
        await expectLater(
          pkce.signIn((url) async {
            await _get(
              pkce.redirectUri.replace(
                queryParameters: {
                  "state": url.queryParameters["state"]!,
                  ...extra,
                },
              ),
            );
          }),
          throwsA(
            isA<BrowserSignInException>().having(
              (e) => e.message,
              "message",
              extra.isEmpty ? contains("no code") : contains("access_denied"),
            ),
          ),
        );
      }
    });

    test("takes only the first answer of the browser", () async {
      final pkce = await signIn();
      final tokens = await pkce.signIn((url) async {
        final state = url.queryParameters["state"];
        await _get(
          pkce.redirectUri.replace(
            queryParameters: {"code": "1", "state": state},
          ),
        );
        await _get(
          pkce.redirectUri.replace(
            queryParameters: {"code": "2", "state": state},
          ),
        );
      });
      expect(tokens.accessToken, "a");
      expect(token.forms.single["code"], "1");
    });

    test("times out when the browser never comes back", () async {
      final pkce = await signIn(timeout: const Duration(milliseconds: 50));
      await expectLater(
        pkce.signIn((_) async {}),
        throwsA(
          isA<BrowserSignInException>().having(
            (e) => e.failure.problem,
            "problem",
            SourceProblem.signInTookTooLong,
          ),
        ),
      );
    });

    test("says when its port is taken", () async {
      final busy = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => busy.close(force: true));
      final pkce = PkceSignIn(
        authorizeUrl: Uri.parse("http://127.0.0.1:1/authorize"),
        tokenUrl: token.url,
        clientId: "c",
        clientSecret: "s",
        port: busy.port,
      );
      await expectLater(
        pkce.signIn((_) async {}),
        throwsA(
          isA<BrowserSignInException>().having(
            (e) => e.failure.problem,
            "problem",
            SourceProblem.portInUse,
          ),
        ),
      );
    });

    test("has a default port", () {
      expect(
        PkceSignIn(
          authorizeUrl: Uri.parse("http://x/a"),
          tokenUrl: Uri.parse("http://x/t"),
          clientId: "c",
          clientSecret: "s",
        ).redirectUri.port,
        PkceSignIn.defaultPort,
      );
    });
  });

  group("refresh", () {
    PkceSignIn pkce() => PkceSignIn(
      authorizeUrl: Uri.parse("http://127.0.0.1:1/authorize"),
      tokenUrl: token.url,
      clientId: "cid",
      clientSecret: "sec",
    );
    final old = OAuthTokens(
      accessToken: "old",
      refreshToken: "keep",
      expires: DateTime.utc(2000),
    );

    test("trades the refresh token for new tokens", () async {
      token.body = '{"access_token": "new"}';
      final fresh = await pkce().refresh(old);
      expect(fresh.accessToken, "new");
      expect(fresh.refreshToken, "keep");
      expect(token.forms.single["grant_type"], "refresh_token");
      expect(token.forms.single["refresh_token"], "keep");
    });

    test("needs a refresh token", () {
      expect(
        () => pkce().refresh(
          OAuthTokens(accessToken: "a", expires: DateTime.utc(2000)),
        ),
        throwsA(isA<RemoteAuthException>()),
      );
    });

    test("says when the credentials are refused", () async {
      for (final status in [400, 401]) {
        token.status = status;
        await expectLater(
          pkce().refresh(old),
          throwsA(isA<RemoteAuthException>()),
        );
      }
    });

    test("says what the server answered otherwise", () async {
      token.status = 500;
      await expectLater(
        pkce().refresh(old),
        throwsA(
          isA<BrowserSignInException>().having(
            (e) => e.failure.status,
            "status",
            500,
          ),
        ),
      );
    });

    test("says when the answer is not JSON or not an object", () async {
      for (final body in ["not json", "[1]"]) {
        token.body = body;
        await expectLater(
          pkce().refresh(old),
          throwsA(isA<BrowserSignInException>()),
        );
      }
    });

    test("says when the server cannot be reached", () async {
      final port = await _freePort();
      await expectLater(
        PkceSignIn(
          authorizeUrl: Uri.parse("http://127.0.0.1:1/authorize"),
          tokenUrl: Uri.parse("http://127.0.0.1:$port/token"),
          clientId: "c",
          clientSecret: "s",
        ).refresh(old),
        throwsA(isA<BrowserSignInException>()),
      );
    });
  });
}
