import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:flutter_test/flutter_test.dart";
import "package:sqlite3/sqlite3.dart";

void main() {
  test("a report has no value of an SQL statement that failed", () {
    final Database db = sqlite3.openInMemory();
    addTearDown(db.close);
    db.execute("CREATE TABLE playlists (name TEXT CHECK (name = ''))");
    try {
      db.execute("INSERT INTO playlists (name) VALUES (?)", ["Road\ntrip"]);
      fail("wrote a name that the table refuses");
    } on SqliteException catch (error) {
      // What this guards against is what the package writes.
      expect("$error", contains("Road\ntrip"));
      final String text = ReportRedactor().text("$error");
      expect(text, contains("INSERT INTO playlists"));
      expect(text, endsWith("parameters: <values>"));
    }
  });

  test("a report has no source's name, address or folder", () {
    const Map<SourceProblem, String> subjects = {
      SourceProblem.noSavedPassword: "Dad's NAS",
      SourceProblem.cannotSubscribe: "Dad's NAS",
      SourceProblem.sourceRemoved: "amped-source://dad/NAS",
      SourceProblem.notAFile: "Dad's NAS",
      SourceProblem.fileNotFound: "Dad's NAS",
      SourceProblem.cannotConnect: "smb://nas/Dad's%20NAS",
    };
    for (final MapEntry(key: problem, value: subject) in subjects.entries) {
      final error = SourceException.problem(
        problem,
        subject: subject,
        reason: "timed out",
      );
      final String text = ReportRedactor().text("$error");
      expect(
        text.toLowerCase(),
        allOf(isNot(contains("nas")), isNot(contains("dad"))),
        reason: "$problem",
      );
    }
  });
}
