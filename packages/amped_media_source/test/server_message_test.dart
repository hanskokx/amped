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

    test("is the words of a short error page, such as a proxy's", () {
      expect(
        serverMessage(
          "<html>\n<head><title>400 Bad Request</title></head>\n<body>\n"
          "<center><h1>400 Bad Request</h1></center>\n"
          "<center>The plain HTTP request was sent to HTTPS port</center>\n"
          "<hr><center>nginx</center>\n</body>\n</html>",
        ),
        "400 Bad Request The plain HTTP request was sent to HTTPS port nginx",
      );
    });

    test("is nothing for a whole page", () {
      expect(serverMessage("<html>${"words " * 400}</html>"), isNull);
    });

    test("is nothing when it said nothing readable", () {
      expect(serverMessage(""), isNull);
      expect(serverMessage("<html></html>"), isNull);
      expect(serverMessage("x" * 400), isNull);
      expect(serverMessage('{"status": 500}'), isNull);
      expect(serverMessage("{not json"), isNull);
    });
  });

  group("what is told of a failed answer", () {
    test("is the server's own message when it gave one", () {
      expect(
        failureFor(500, "Internal Server Error", "Disk full."),
        const SourceFailure.text("Disk full."),
      );
    });

    test("is the status, the reason and the request when it gave none", () {
      expect(
        failureFor(400, "Bad Request", null, path: "/library/sections/1/all"),
        const SourceFailure.problem(
          SourceProblem.serverAnswered,
          status: 400,
          reason: "Bad Request",
          path: "/library/sections/1/all",
        ),
      );
      expect(
        failureFor(418, null, null).english,
        "The server answered 418.",
      );
      expect(
        failureFor(404, "Not Found", null, path: "/a").english,
        "The server answered 404 Not Found to /a.",
      );
    });
  });

  test("the failure of an exception is what it says, or its text", () {
    expect(
      sourceFailureOf(const SourceException("Disk full.")),
      const SourceFailure.text("Disk full."),
    );
    expect(
      sourceFailureOf(
        const RemoteAuthException.problem(SourceProblem.tokenRefused),
      ),
      const SourceFailure.problem(SourceProblem.tokenRefused),
    );
    expect(
      sourceFailureOf(const FormatException("bad")),
      const SourceFailure.text("FormatException: bad"),
    );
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
