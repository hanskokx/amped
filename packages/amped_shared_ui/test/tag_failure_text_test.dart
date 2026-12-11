import "package:amped_l10n/amped_l10n.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_tags/amped_tags.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  final l10n = lookupAppLocalizations(const Locale("en"));

  test("what the system said is told as it was", () {
    expect(
      tagFailureOf(const FileSystemLikeError("no such file")).describe(l10n),
      "FileSystemLikeError: no such file",
    );
  });

  test(
    "every problem the tag writer finds has words, and the log has English",
    () {
      for (final problem in TagProblem.values) {
        final failure = tagFailureOf(TagWriteException.problem(problem));

        expect(failure, TagFailure.problem(problem));
        expect(failure.describe(l10n), isNotEmpty, reason: problem.name);
        expect(failure.english, failure.describe(l10n), reason: problem.name);
      }
    },
  );
}

class FileSystemLikeError {
  const FileSystemLikeError(this.message);

  final String message;

  @override
  String toString() => "FileSystemLikeError: $message";
}
