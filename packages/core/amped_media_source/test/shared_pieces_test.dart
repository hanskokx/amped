import "dart:convert";
import "dart:io";

import "package:amped_media_source/amped_media_source.dart";
import "package:test/test.dart";

void main() {
  group("TrackTags", () {
    const base = TrackTags(
      "p",
      artist: "a",
      album: "b",
      title: "t",
      trackNumber: 1,
      discNumber: 2,
      year: 1999,
      duration: Duration(seconds: 3),
      bitrate: 4,
      sampleRate: 5,
      channels: 2,
      genres: ["x", "y"],
      imageUrl: "i",
      description: "d",
      showDescription: "sd",
      series: "s",
      showImageUrl: "si",
      seasonImageUrl: "ssi",
      artistImageUrl: "ai",
      ratingId: "rid",
      progress: 0.5,
      rating: 3,
    );

    test("with progress and rating copy everything else", () {
      final changed = base.withProgress(0.9).withRating(5);
      expect(changed.progress, 0.9);
      expect(changed.rating, 5);
      expect(changed.artist, "a");
      expect(changed.genres, ["x", "y"]);
      expect(changed.ratingId, "rid");
      expect(base.withProgress(null).progress, isNull);
      expect(base.withRating(null).rating, isNull);
      expect(base.progress, 0.5);
    });

    test("equal tags are equal, and any difference shows", () {
      expect(base, base.withProgress(0.5));
      expect(base.hashCode, base.withProgress(0.5).hashCode);
      expect(base == base.withProgress(0.6), isFalse);
      expect(base == base.withRating(4), isFalse);
      expect(
        const TrackTags("p", genres: ["a"]) ==
            const TrackTags("p", genres: ["b"]),
        isFalse,
      );
      expect(
        const TrackTags("p", genres: ["a"]) ==
            const TrackTags("p", genres: ["a", "b"]),
        isFalse,
      );
      expect(const TrackTags("p") == const TrackTags("q"), isFalse);
      expect(
        TrackTags("p", published: DateTime.utc(2020)) ==
            TrackTags("p", published: DateTime.utc(2021)),
        isFalse,
      );
      expect(base == Object(), isFalse);
    });
  });

  group("SourceFailure", () {
    test("what the user named is not in the English of the log", () {
      for (final problem in [
        SourceProblem.noSavedPassword,
        SourceProblem.cannotSubscribe,
        SourceProblem.sourceRemoved,
        SourceProblem.notAFile,
        SourceProblem.fileNotFound,
      ]) {
        final error = SourceException.problem(problem, subject: "Dad's NAS");
        expect("$error", isNot(contains("NAS")), reason: "$problem");
        expect(error.failure.subject, "Dad's NAS");
      }
    });

    test("every problem has English text", () {
      for (final problem in SourceProblem.values) {
        final failure = SourceFailure.problem(
          problem,
          subject: "Subj",
          status: 418,
          reason: "Teapot",
          path: "/x",
        );
        expect(failure.english, isNotEmpty, reason: "$problem");
        expect("$failure", failure.english);
        final bare = SourceFailure.problem(problem, status: 1);
        expect(bare.english, isNotEmpty, reason: "$problem");
      }
      expect(
        const SourceFailure.problem(
          SourceProblem.serverAnswered,
          status: 404,
          reason: "Not Found",
          path: "/a",
        ).english,
        "The server answered 404 Not Found to /a.",
      );
      expect(
        const SourceFailure.problem(
          SourceProblem.serverAnswered,
          status: 500,
        ).english,
        "The server answered 500.",
      );
      expect(
        const SourceFailure.problem(SourceProblem.noAnswer).english,
        "The server did not answer.",
      );
      expect(
        const SourceFailure.problem(
          SourceProblem.reportedError,
          subject: "7",
        ).english,
        "Error 7",
      );
    });

    test("equality covers every field", () {
      const a = SourceFailure.problem(SourceProblem.notFound, subject: "x");
      expect(
        a,
        const SourceFailure.problem(SourceProblem.notFound, subject: "x"),
      );
      expect(
        a.hashCode,
        const SourceFailure.problem(
          SourceProblem.notFound,
          subject: "x",
        ).hashCode,
      );
      expect(a == const SourceFailure.problem(SourceProblem.notFound), isFalse);
      expect(const SourceFailure.text("a"), const SourceFailure.text("a"));
      expect(a == Object(), isFalse);
    });
  });

  group("SourceException", () {
    test("keeps text and structured failures", () {
      expect(const SourceException("plain").message, "plain");
      expect(
        const SourceException("plain").toString(),
        "SourceException: plain",
      );
      const problem = SourceException.problem(
        SourceProblem.notFound,
        subject: "S",
        status: 404,
        reason: "r",
        path: "/p",
      );
      expect(problem.failure.status, 404);
      expect(problem.failure.path, "/p");
      expect(problem.message, "Not found on S.");
      expect(SourceException.from(problem.failure).failure, problem.failure);
      expect(SourceException.from(const SourceFailure.text("t")).message, "t");
    });

    test("sourceFailureOf names any error", () {
      expect(sourceFailureOf(const SourceException("a")).english, "a");
      expect(sourceFailureOf(StateError("b")).english, contains("b"));
      expect(const RemoteAuthException("x").message, "x");
      expect(
        RemoteAuthException.from(const SourceFailure.text("y")).message,
        "y",
      );
      expect(
        const RemoteAuthException.problem(SourceProblem.signInExpired).message,
        isNotEmpty,
      );
    });
  });

  group("SourceLocation", () {
    tearDown(() {
      SourceLocation.resolver = null;
      SourceLocation.artworkResolver = null;
    });

    test("tells which items play in the video engine", () {
      expect(
        SourceLocation.playsInVideoEngine(SourceLocation.build("s", "a.M4A")),
        isTrue,
      );
      expect(
        SourceLocation.playsInVideoEngine(SourceLocation.build("s", "a.mp3")),
        isFalse,
      );
      expect(SourceLocation.playsInVideoEngine("/music/a.m4a"), isFalse);
      expect(SourceLocation.extensionOfItem("noext"), "");
      expect(SourceLocation.extensionOfItem("a.B.FLAC"), "flac");
    });

    test("rejects locations that are not one item of one source", () {
      expect(SourceLocation.parse("amped-source:///x"), isNull);
      expect(SourceLocation.parse("amped-source://s/a/b"), isNull);
    });

    test(
      "resolves through the app's resolver, and only its own locations",
      () async {
        final location = SourceLocation.build("s", "1");
        expect(await SourceLocation.resolve(location), location);
        SourceLocation.resolver = (l) async => "resolved:$l";
        expect(await SourceLocation.resolve(location), "resolved:$location");
        expect(await SourceLocation.resolve("/plain"), "/plain");
      },
    );

    test("fetches artwork only for its own locations", () async {
      final location = SourceLocation.build("s", "1");
      expect(await SourceLocation.artwork(location), isNull);
      SourceLocation.artworkResolver = (l) async =>
          utf8.encode(l).buffer.asUint8List();
      expect(await SourceLocation.artwork(location), isNotNull);
      expect(await SourceLocation.artwork("/plain"), isNull);
    });
  });

  group("decodeJson", () {
    test("decodes small and large texts", () async {
      expect(await decodeJson('{"a": 1}'), {"a": 1});
      final big = jsonEncode({"list": List.filled(20000, "padding")});
      expect(((await decodeJson(big))! as Map)["list"], hasLength(20000));
    });
  });

  group("ratingStars", () {
    test("scales to five stars", () {
      expect(ratingStars(null), isNull);
      expect(ratingStars(0), isNull);
      expect(ratingStars("x"), isNull);
      expect(ratingStars(3), 3);
      expect(ratingStars(10, outOf: 10), 5);
      expect(ratingStars(1, outOf: 10), 1);
      expect(ratingStars(99), 5);
    });
  });

  group("readServerMessage", () {
    test("reads a JSON or text message from a response body", () async {
      expect(
        await readServerMessage(Stream.value(utf8.encode('{"message":"No"}'))),
        "No",
      );
      expect(
        await readServerMessage(Stream.value(utf8.encode("Plain words"))),
        isNotNull,
      );
      final huge = Stream.value(List.filled(10000, 65));
      await readServerMessage(huge);
    });

    test("failureFor prefers what the server said", () {
      expect(failureFor(500, "r", "said").english, "said");
      expect(failureFor(500, "r", null, path: "/p").status, 500);
    });

    test("failureOf reads a real response", () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) {
        request.response
          ..statusCode = 503
          ..write('{"error":"Down for now"}')
          ..close();
      });
      final client = HttpClient();
      addTearDown(() => client.close(force: true));
      final response = await (await client.getUrl(
        Uri.parse("http://127.0.0.1:${server.port}/x"),
      )).close();
      expect((await failureOf(response, path: "/x")).english, "Down for now");
    });
  });

  test("the owner of bookmarks is named without a login", () {
    expect(ownerOfBookmarks("https://x.org/m", "ann"), "https://x.org/m ann");
    expect(
      ownerOfBookmarks("https://ann:secret@x.org/m", "ann"),
      "https://x.org/m ann",
    );
  });
}
