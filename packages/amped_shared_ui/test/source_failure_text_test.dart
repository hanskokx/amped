import "package:amped_l10n/amped_l10n.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  final l10n = lookupAppLocalizations(const Locale("en"));
  String say(SourceFailure failure) => failure.describe(l10n);

  test("what a server said is told as it was", () {
    expect(say(const SourceFailure.text("Disk full.")), "Disk full.");
  });

  test("a refused request names its status, its request and the usual cause", () {
    expect(
      say(
        const SourceFailure.problem(
          SourceProblem.serverAnswered,
          status: 400,
          reason: "Bad Request",
          path: "/library/sections",
        ),
      ),
      startsWith(
        "The server answered 400 Bad Request to /library/sections. "
        "Check the address",
      ),
    );
    expect(
      say(
        const SourceFailure.problem(
          SourceProblem.serverAnswered,
          status: 404,
          reason: "Not Found",
        ),
      ),
      "The server answered 404 Not Found. Check the address; nothing is there.",
    );
    expect(
      say(
        const SourceFailure.problem(
          SourceProblem.serverAnswered,
          status: 502,
          reason: "Bad Gateway",
        ),
      ),
      "The server answered 502 Bad Gateway. "
      "The server has a problem; try again later.",
    );
    expect(
      say(
        const SourceFailure.problem(
          SourceProblem.serverAnswered,
          status: 418,
        ),
      ),
      "The server answered 418.",
    );
  });

  test(
    "a problem about a service names it, and one about the server does not",
    () {
      expect(
        say(
          const SourceFailure.problem(
            SourceProblem.notAServer,
            subject: "Plex",
          ),
        ),
        "That is not a Plex server.",
      );
      expect(
        say(const SourceFailure.problem(SourceProblem.noAnswer)),
        "The server did not answer.",
      );
      expect(
        say(
          const SourceFailure.problem(
            SourceProblem.noAnswer,
            subject: "SoundCloud",
          ),
        ),
        "SoundCloud did not answer.",
      );
    },
  );

  test("every problem has words in English and in the log", () {
    for (final problem in SourceProblem.values) {
      final failure = SourceFailure.problem(
        problem,
        subject: "x",
        status: 500,
      );
      expect(say(failure), isNotEmpty, reason: problem.name);
      expect(failure.english, isNotEmpty, reason: problem.name);
    }
  });
}
