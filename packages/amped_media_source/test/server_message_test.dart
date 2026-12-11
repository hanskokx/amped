import "dart:convert";

import "package:amped_media_source/amped_media_source.dart";
import "package:test/test.dart";

void main() {
  group("what a server says is wrong", () {
    test("is the message of a JSON error", () {
      expect(
        serverMessage('{"message": "Library is being scanned."}'),
        "Library is being scanned.",
      );
      expect(serverMessage('{"error": "invalid_grant"}'), "invalid_grant");
      expect(
        serverMessage('{"error": {"message": "Token expired"}}'),
        "Token expired",
      );
    });

    test("is the first error of a list, such as Plex sends", () {
      expect(
        serverMessage('{"errors": [{"code": 1001, "message": "Bad PIN"}]}'),
        "Bad PIN",
      );
    });

    test("is the title of a problem detail when there is nothing better", () {
      expect(
        serverMessage('{"title": "Bad Request", "status": 400}'),
        "Bad Request",
      );
      expect(
        serverMessage('{"title": "Bad Request", "detail": "No such user."}'),
        "No such user.",
      );
    });

    test("is a short plain text as it is", () {
      expect(serverMessage("  Unauthorized \n"), "Unauthorized");
    });

    test("is nothing when it said nothing readable", () {
      expect(serverMessage(""), isNull);
      expect(serverMessage("<html><body>Oops</body></html>"), isNull);
      expect(serverMessage("x" * 400), isNull);
      expect(serverMessage('{"status": 500}'), isNull);
      expect(serverMessage("{not json"), isNull);
    });
  });

  test("a body is read from its start, however long it is", () async {
    final body = Stream.fromIterable([
      utf8.encode("Server is "),
      utf8.encode("busy."),
    ]);

    expect(await readServerMessage(body), "Server is busy.");
    expect(
      await readServerMessage(Stream.value(utf8.encode("y" * 100000))),
      isNull,
    );
  });
}
