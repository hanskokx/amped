import "package:amped_logging/amped_logging.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  group("redact", () {
    test("masks a Plex token and keeps the rest of the URL", () {
      expect(
        redact(
          "http://nas:32400/library/parts/1/file.flac?X-Plex-Token=abc123",
        ),
        "http://nas:32400/library/parts/1/file.flac?X-Plex-Token=***",
      );
    });

    test("masks a token among other parameters", () {
      expect(
        redact("http://h/a?x=1&X-Plex-Token=abc&y=2"),
        "http://h/a?x=1&X-Plex-Token=***&y=2",
      );
    });

    test("masks Jellyfin's api_key and Audiobookshelf's token", () {
      expect(
        redact("http://j/Audio/1/stream?api_key=secret"),
        endsWith("=***"),
      );
      expect(
        redact("http://a/api/items/1/cover?token=eyJhbGciOi.x.y&w=1"),
        "http://a/api/items/1/cover?token=***&w=1",
      );
    });

    test("masks an auth parameter", () {
      expect(redact("http://h/a?auth=abc&x=1"), "http://h/a?auth=***&x=1");
    });

    test("masks Subsonic's token, salt and legacy password", () {
      expect(
        redact("http://s/rest/stream?u=bob&t=0123abcd&s=salty&v=1.16&c=amped"),
        "http://s/rest/stream?u=bob&t=***&s=***&v=1.16&c=amped",
      );
      expect(redact("http://s/rest/ping?u=bob&p=enc:7365"), contains("p=***"));
    });

    test("leaves t, s and p alone on a URL that is not Subsonic's", () {
      expect(redact("http://h/a?t=1&s=2&p=3"), "http://h/a?t=1&s=2&p=3");
    });

    test("masks Authorization headers of every kind", () {
      expect(
        redact("Authorization: Bearer abc.def"),
        "Authorization: Bearer ***",
      );
      expect(
        redact("Authorization: OAuth 2-99999"),
        "Authorization: OAuth ***",
      );
      expect(
        redact("{Authorization: Basic dXNlcjpwdw==}"),
        isNot(contains("dXNl")),
      );
      expect(
        redact('Authorization: MediaBrowser Client="Amped", Token="tok123"'),
        isNot(contains("tok123")),
      );
    });

    test("masks token headers and fields", () {
      expect(redact("X-Plex-Token: abc"), "X-Plex-Token: ***");
      expect(redact('{"access_token":"abc","x":1}'), isNot(contains("abc")));
      expect(
        redact("{X-Plex-Token: abc, Accept: json}"),
        isNot(contains("abc")),
      );
    });

    test("masks credentials inside a URL's user info", () {
      expect(redact("smb://bob:hunter2@nas/share"), "smb://bob:***@nas/share");
    });

    test("masks a password that is not encoded, up to the host", () {
      for (final login in ["bob:my pass", "bob:p@ss", "bob lee:p:ss"]) {
        final name = login.split(":").first;
        expect(
          redact("no smb://$login@nas/share/a b.mp3"),
          "no smb://$name:***@nas/share/a b.mp3",
        );
      }
    });

    test("leaves an address after a path alone", () {
      const text = "http://nas:80/a: ask bob@nas";
      expect(redact(text), text);
    });

    test("masks every URL in an exception message", () {
      final error = Exception(
        "Connection closed, uri = http://h/a?X-Plex-Token=abc&b=1 "
        "then http://h/b?api_key=xyz",
      );
      final text = redactError(error);
      expect(text, isNot(contains("abc")));
      expect(text, isNot(contains("xyz")));
      expect(text, contains("b=1"));
    });

    test("masks a whole quoted value, whatever is in it", () {
      const cases = {
        '{"user":"ann","password":"correct horse, battery"':
            '{"user":"ann","password":"***"',
        '{"user":"ann","password":"correct horse, bat':
            '{"user":"ann","password":"***',
        '{"password":"p&ssw0rd","x":1}': '{"password":"***","x":1}',
        r'{"password":"hun\"ter2","x":1}': '{"password":"***","x":1}',
        r'{\"password\":\"a b, c\",\"x\":1}': r'{\"password\":\"***\",\"x\":1}',
        "password = 'it's here' now": "password = '***' now",
        "password=p&ssw0rd": "password=***",
        "password=abc&x=1": "password=***&x=1",
      };
      for (final MapEntry(key: input, value: expected) in cases.entries) {
        expect(redact(input), expected, reason: input);
      }
    });

    test("masks cookies and other credential fields", () {
      const lines = [
        "Cookie: sid=Secret; other=Secret",
        '{"Set-Cookie":"sid=Secret; Path=/"}',
        "X-Api-Key: Secret",
        "passwd=Secret",
        "session_id: Secret",
        '{"Authorization":"Secret"}',
      ];
      for (final line in lines) {
        expect(redact(line), isNot(contains("Secret")), reason: line);
        expect(redact(line), contains("***"), reason: line);
      }
    });

    test("a long run of spaces does not hold the app up", () {
      final text = "authorization:${" " * 100000}";
      expect(redact(text) == text, isTrue);
      expect(redact("${text}Secret").contains("Secret"), isFalse);
    }, timeout: const Timeout(Duration(seconds: 10)));

    test("leaves ordinary text and empty text alone", () {
      expect(redact(""), "");
      expect(
        redact("Could not scan /Music/Tokens"),
        "Could not scan /Music/Tokens",
      );
    });
  });
}
