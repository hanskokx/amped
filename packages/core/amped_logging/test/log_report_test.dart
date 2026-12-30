import "dart:convert";
import "dart:io";

import "package:amped_logging/amped_logging.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  const String environment = "- Amped: 1.0.0 (1)\n- System: macos 27.2.0.1";
  const String crashed =
      "Previous run (did not end cleanly (crashed or was killed))";
  const String ended = "Previous run (ended, or stopped in the background)";
  const String thisRun = "This run";
  final DateTime start = DateTime(2026, 12, 30, 14);

  LogEntry entry(
    int second,
    String message, {
    String level = "debug",
    Map<String, Object?> metadata = const {},
    String? stackTrace,
  }) => LogEntry(
    time: start.add(Duration(seconds: second)),
    level: level,
    message: message,
    metadata: metadata,
    stackTrace: stackTrace,
  );

  /// [count] different entries, about 100 characters each in a report.
  List<LogEntry> entries(int count, String name, {String level = "debug"}) => [
    for (int i = 0; i < count; i++)
      entry(i, name, level: level, metadata: {"n": "$i.", "x": "x" * 50}),
  ];

  String build({
    String about = environment,
    List<LogEntry> current = const [],
    LogRun? previous,
    int maxCharacters = 58000,
  }) => LogReport.build(
    environment: about,
    current: current,
    previous: previous,
    maxCharacters: maxCharacters,
  );

  /// What [report] says about the run before, and about this one.
  (String, String) split(String report) {
    final int at = report.indexOf("\n$thisRun\n");
    return (report.substring(0, at), report.substring(at));
  }

  int count(String text, String part) => part.allMatches(text).length;

  group("size", () {
    for (final bool clean in [true, false]) {
      test("never over 58000 characters, clean: $clean", () {
        final String report = build(
          current: entries(5000, "now"),
          previous: LogRun(
            entries: entries(5000, "before"),
            endedCleanly: clean,
          ),
        );
        expect(report.length, lessThanOrEqualTo(58000));
        expect(report.length, greaterThan(57000));
        expect(report, contains("n=4999."));
        expect(report, contains("entries left out]"));
      });
    }

    test("never over when entries are huge or repeat", () {
      final String report = build(
        current: [
          for (int i = 0; i < 3000; i++)
            entry(
              i,
              "m",
              level: "error",
              metadata: {"n": i ~/ 3, "x": "word " * 2000},
              stackTrace: "#0 main (package:a/a.dart:1)\n" * 500,
            ),
        ],
        previous: LogRun(
          entries: entries(300, "before", level: "error"),
          endedCleanly: false,
        ),
      );
      expect(report.length, lessThanOrEqualTo(58000));
      expect(report, contains("(repeated 3 times)"));
    });

    for (final int length in [59900, 70000]) {
      test("never over with an environment of $length characters", () {
        for (final int limit in [58000, 1000]) {
          for (final LogRun? previous in [
            null,
            LogRun(entries: entries(5000, "before"), endedCleanly: true),
            LogRun(entries: entries(5000, "before"), endedCleanly: false),
          ]) {
            final String report = build(
              about: "- Amped\n~~~~\n${"y" * length}",
              current: entries(5000, "now"),
              previous: previous,
              maxCharacters: limit,
            );
            expect(report.length, lessThanOrEqualTo(limit));
            expect(report, startsWith("**Environment**\n- Amped\n"));
            expect(count(report, "~~~~\n"), 2);
            expect(report, endsWith("~~~~\n"));
            expect(LogReport.logOf(report), contains("$thisRun\n["));
            if (previous != null) expect(report, contains("Previous run ("));
          }
        }
      });
    }

    test("a cut does not split a character in two", () {
      final String report = build(
        about: "🎵" * 9000,
        current: [
          for (int i = 0; i < 2; i++)
            entry(i, "${"x" * i}${"🎵" * 9000}", level: "error"),
        ],
      );
      expect(count(report, "…"), 3);
      expect(utf8.decode(utf8.encode(report)), report);
    });

    test("debug lines are dropped before warnings", () {
      final String report = build(
        current: [
          for (int i = 0; i < 5000; i++)
            entry(
              i,
              i % 50 == 0 ? "bad" : "noise",
              level: i % 50 == 0 ? "warning" : "debug",
              metadata: {"n": "$i."},
            ),
        ],
      );
      expect(count(report, "WARNING bad"), 100);
      expect(report, isNot(contains(" n=1.\n")));
      expect(report, contains("DEBUG noise n=4999."));
      expect(report.indexOf("n=4950."), lessThan(report.indexOf("n=4951.")));
    });

    test("no debug line stays when a warning had to go", () {
      final String report = build(
        current: [
          ...entries(2000, "bad", level: "warning"),
          entry(2000, "noise"),
        ],
      );
      expect(report, isNot(contains("noise")));
      expect(report, contains("n=1999."));
    });
  });

  group("the run before", () {
    test("a crashed run is included, marked, and its last 100 lines kept", () {
      final String report = build(
        current: entries(5000, "now", level: "error"),
        previous: LogRun(entries: entries(500, "old"), endedCleanly: false),
      );
      expect(report, contains(crashed));
      final (String before, String now) = split(report);
      expect(count(before, "DEBUG old"), 100);
      expect(before, contains("n=400."));
      expect(before, contains("n=499."));
      expect(now, contains("ERROR now n=4999."));
    });

    for (final String level in ["debug", "error"]) {
      test("a crashed run's $level lines leave room for this one", () {
        final String report = build(
          current: entries(5000, "now"),
          previous: LogRun(
            entries: [
              for (int i = 0; i < 300; i++)
                entry(i, "$i. ${"word " * 700}", level: level),
            ],
            endedCleanly: false,
          ),
        );
        final (String before, String now) = split(report);
        expect(now.length, greaterThanOrEqualTo(10000));
        expect(now, contains("n=4999."));
        expect(before, contains(" 299. word"));
        expect(report.length, greaterThan(50000));
      });
    }

    test("a cleanly marked run is included, labelled, with up to 15000 "
        "characters", () {
      final String report = build(
        current: entries(5000, "now", level: "error"),
        previous: LogRun(entries: entries(5000, "old"), endedCleanly: true),
      );
      expect(report, contains(ended));
      // This run's errors come before the debug lines of the other.
      expect(split(report).$1, isNot(contains("DEBUG old")));

      final String quiet = build(
        current: entries(5000, "now"),
        previous: LogRun(entries: entries(5000, "old"), endedCleanly: true),
      );
      final String before = split(quiet).$1.substring(quiet.indexOf(ended));
      expect(before.length, inInclusiveRange(14000, 15000));
      expect(before, contains("n=4999."));
    });

    test("what a clean run does not use goes to this one", () {
      final String report = build(
        current: entries(5000, "now"),
        previous: LogRun(entries: entries(3, "old"), endedCleanly: true),
      );
      final (String before, String now) = split(report);
      expect(count(before, "DEBUG old"), 3);
      expect(now.length, greaterThan(56000));
    });

    test("a crashed run takes what this one does not use", () {
      final String report = build(
        current: entries(3, "now"),
        previous: LogRun(entries: entries(5000, "old"), endedCleanly: false),
      );
      expect(split(report).$1.length, greaterThan(56000));
    });

    test("none is not mentioned", () {
      final String report = build(current: [entry(0, "now")]);
      expect(report, isNot(contains("Previous run")));
      expect(report, contains(thisRun));
    });

    test("one whose last line is half written still makes a report", () {
      final Directory folder = Directory.systemTemp.createTempSync("report");
      addTearDown(() => folder.deleteSync(recursive: true));
      LogFile.open(folder, writer: "app")
        ..add(entry(0, "the last whole line"))
        ..close();
      File("${folder.path}/app.current.a.log").writeAsStringSync(
        '{"t":"2026-12-30T14:00:01Z","l":"debug","m":"hal',
        mode: FileMode.append,
      );
      LogFile.open(folder, writer: "app").close();
      final String report = build(
        previous: LogFile.previousRun(folder, writer: "app"),
      );
      expect(report, contains(crashed));
      expect(report, contains("the last whole line"));
      expect(report, isNot(contains("hal\n")));
    });
  });

  group("a line", () {
    test("says when, how bad, where and what", () {
      final String report = build(
        current: [
          entry(
            5,
            "Could not load",
            level: "warning",
            metadata: {
              "module": "Skins",
              "method": "load",
              "filenameAndLineNumber": "amped/src/skins.dart:12",
              "skin": "Alpha",
              "count": 3,
              "error": "bad thing",
            },
            stackTrace:
                "#0 Skins.load (package:amped/src/skins.dart:12)\n"
                "#1 main (package:amped/main.dart:3)\n",
          ),
        ],
      );
      expect(
        report,
        contains(
          "\n12-30 14:00:05.000 WARNING [Skins][load] Could not load "
          'skin=Alpha count=3 error="bad thing"\n'
          "    #0 Skins.load (package:amped/src/skins.dart:12)\n"
          "    #1 main (package:amped/main.dart:3)\n",
        ),
      );
    });

    test("cannot end the block it is in", () {
      final String report = build(
        current: [
          entry(0, "a", metadata: {"skin": "~~~~ ``` ~~~"}),
        ],
      );
      expect(count(report, "~~~"), 2);
      expect(report, isNot(contains("```")));
    });

    test("identical lines in a row are one line with a count", () {
      final String report = build(
        current: [
          entry(0, "first"),
          for (int i = 1; i <= 4000; i++) entry(i, "again", level: "error"),
          entry(4001, "last"),
        ],
      );
      expect(report, contains("(repeated 4000 times)"));
      expect(count(report, "ERROR again"), 1);
      expect(report, contains("first"));
      expect(report, contains("last"));
      expect(report, isNot(contains("left out")));
    });

    test("lines that differ only in what is private are one line", () {
      final String report = build(
        current: [
          for (int i = 0; i < 9; i++)
            entry(i, "gone", metadata: {"path": "/Users/ann/$i"}),
        ],
      );
      expect(report, contains("gone path=<path> (repeated 9 times)"));
    });

    test("a few lines taking turns cannot fill the report", () {
      final String report = build(
        current: [
          entry(0, "the cause", level: "error"),
          for (int i = 1; i < 6000; i++)
            entry(i, i.isEven ? "tick" : "tock", level: "error"),
        ],
      );
      expect(report, contains("the cause"));
      expect(count(report, "ERROR tick"), lessThanOrEqualTo(20));
      expect(report, contains("earlier ones left out)"));
    });
  });

  group("privacy", () {
    test("nothing private comes out", () {
      final List<LogEntry> secrets = [
        entry(
          0,
          "Open failed for /Users/annabel/Music/Séance.flac",
          level: "warning",
          metadata: {
            "path": r"C:\Users\Annabel\Music",
            "file": "Holiday.flac",
            "url": "http://nas.local:32400/library?token=abc123",
            "host": "livingroom",
            "error":
                "PathNotFoundException: Cannot open file, path = "
                "'/Volumes/My Disk/b c.mp3' (OS Error: No such file, "
                "errno = 2)",
            "nested": {
              "playlist": "Wedding",
              "at": ["10.0.0.7:445"],
            },
          },
          stackTrace: "#0 read (file:///Users/annabel/dev/a.dart:1:2)",
        ),
        // Must not hide the line after it either.
        entry(1, "Bad", metadata: {"error": "FormatException: Unexpected"}),
        entry(2, "Still here"),
      ];
      final String report = build(
        current: secrets,
        previous: LogRun(entries: secrets, endedCleanly: false),
      );
      for (final String private in [
        ...[
          "annabel",
          "Annabel",
          "Séance",
          "Holiday",
          "nas",
          "32400",
          "abc123",
        ],
        ...["livingroom", "My Disk", "b c", "Wedding", "10.0.0.7"],
      ]) {
        expect(report, isNot(contains(private)));
      }
      expect(count(report, 'file="<file 1>.flac"'), 2);
      expect(count(report, "Still here"), 2);
    });

    test("the environment stays as it is", () {
      expect(build(), contains(environment));
    });
  });

  test("the log can be taken out of a report", () {
    final String log = LogReport.logOf(build(current: [entry(0, "now")]));
    expect(log, startsWith("This run\n"));
    expect(log, endsWith("DEBUG now\n"));
  });

  test("a log of ten thousand entries takes no noticeable time", () {
    final List<LogEntry> many = [
      for (int i = 0; i < 12000; i++)
        entry(
          i,
          "Could not open",
          level: i.isEven ? "warning" : "debug",
          metadata: {
            "path": "/Users/ann/$i.flac",
            "error": "SocketException: Failed host lookup: 'nas$i.local'",
          },
          stackTrace: "#0 main (package:a/a.dart:1)",
        ),
    ];
    final Stopwatch watch = Stopwatch()..start();
    build(
      current: many,
      previous: LogRun(entries: many, endedCleanly: false),
    );
    expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    printOnFailure("${watch.elapsed}");
  });
}
