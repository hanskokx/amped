import "dart:async";
import "dart:convert";
import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  final String dartExecutable =
      "${Platform.environment["FLUTTER_ROOT"]}/bin/cache/dart-sdk/bin/dart";
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync("amped_log_file"));
  tearDown(() {
    Arcane.logger.reset();
    dir.deleteSync(recursive: true);
  });

  LogEntry entry(String message) =>
      LogEntry(time: DateTime(2026), level: "info", message: message);

  /// A whole run that writes [messages].
  void run(List<String> messages, {String writer = "app"}) {
    final LogFile file = LogFile.open(dir, writer: writer);
    messages.map(entry).forEach(file.add);
    file.close();
  }

  File named(String name) => File("${dir.path}/$name");

  Set<String> names() => {
    for (final FileSystemEntity entity in dir.listSync())
      entity.uri.pathSegments.lastWhere((segment) => segment.isNotEmpty),
  };

  LogRun? previous({String writer = "app"}) =>
      LogFile.previousRun(dir, writer: writer);

  List<String>? messages({String writer = "app"}) =>
      previous(writer: writer)?.entries.map((e) => e.message).toList();

  /// Another process that has written "one" and "two" and goes on running.
  Future<Process> startWriter() async {
    final Process process = await Process.start(dartExecutable, [
      "test/tool/write_and_hang.dart",
      dir.path,
    ]);
    addTearDown(() => process.kill(ProcessSignal.sigkill));
    final Future<String> errors = process.stderr.transform(utf8.decoder).join();
    final String said = await process.stdout
        .transform(utf8.decoder)
        .firstWhere((text) => text.contains("written"), orElse: () => "");
    if (said.isEmpty) fail(await errors);
    return process;
  }

  group("LogEntry", () {
    test("comes back from its line as it was", () {
      final LogEntry before = LogEntry(
        time: DateTime(2026, 5, 4, 3, 2, 1, 6, 7),
        level: "error",
        message: "one\ntwo\r ü \u2028",
        metadata: const {
          "count": 3,
          "ok": true,
          "none": null,
          "nested": {
            "list": [1, "a"],
          },
        },
        stackTrace: "#0 a\n#1 b",
      );
      final String line = before.toJsonLine();
      expect(line, isNot(anyOf(contains("\n"), contains("\r"))));
      final LogEntry after = LogEntry.parse(line)!;
      expect(after.time, before.time);
      expect(after.level, before.level);
      expect(after.message, before.message);
      expect(after.metadata, before.metadata);
      expect(after.stackTrace, before.stackTrace);
    });

    test("writes what JSON has no form for as text", () {
      final LogEntry after = LogEntry.parse(
        LogEntry(
          time: DateTime(2026),
          level: "debug",
          message: "m",
          metadata: const {
            "nan": double.nan,
            "duration": Duration(seconds: 1),
            "keys": {1: 2},
          },
        ).toJsonLine(),
      )!;
      expect(after.metadata, {
        "nan": "NaN",
        "duration": "0:00:01.000000",
        "keys": "{1: 2}",
      });
    });

    test("is null for a line that is not an entry", () {
      for (final String line in [
        "",
        '{"t":"',
        "3",
        "{}",
        '{"clean":true}',
        '{"t":"yesterday","l":"info","m":"m"}',
        '{"t":"2026-01-01T00:00:00Z","l":1,"m":"m"}',
        '{"t":"2026-01-01T00:00:00Z","l":"info","m":"m","d":[]}',
        '{"t":"2026-01-01T00:00:00Z","l":"info","m":"m","s":1}',
      ]) {
        expect(LogEntry.parse(line), isNull, reason: line);
      }
    });
  });

  group("LogFile", () {
    test("a killed process leaves every line it wrote", () async {
      final Process process = await startWriter();
      process.kill(ProcessSignal.sigkill);
      await process.exitCode;

      LogFile.open(dir, writer: "app").close();
      expect(messages(), ["one", "two"]);
      expect(previous()!.endedCleanly, isFalse);
    });

    test(
      "a second process cannot open the log until the first is gone",
      () async {
        run(["crashed"]);
        final Process process = await startWriter();
        final Set<String> before = names();

        expect(
          () => LogFile.open(dir, writer: "app"),
          throwsA(isA<FileSystemException>()),
        );
        expect(
          FileLog.open(dir, writer: "app", now: DateTime.now).isFailure,
          isTrue,
        );
        expect(names(), before);
        expect(messages(), ["crashed"]);
        LogFile.open(dir, writer: "background").close();

        process.kill(ProcessSignal.sigkill);
        await process.exitCode;
        LogFile.open(dir, writer: "app").close();
        expect(messages(), ["one", "two"]);
      },
    );

    test("an open that fails lets another process open the log", () async {
      final Directory blocker = Directory("${dir.path}/app.current.a.log")
        ..createSync();
      expect(
        () => LogFile.open(dir, writer: "app"),
        throwsA(isA<FileSystemException>()),
      );
      blocker.deleteSync();
      await startWriter();
    });

    test("a leftover that cannot be deleted does not stop the log", () {
      run(["older"]);
      final File stuck = named("app.previous.b.log")
        ..writeAsStringSync(named("app.current.a.log").readAsStringSync());
      run(["newer"]);
      stuck.writeAsStringSync(
        named("app.previous.a.log").readAsStringSync(),
      );
      IOOverrides.runZoned(
        () => LogFile.open(dir, writer: "app").close(),
        createFile: (path) => path == stuck.path
            ? _Undeletable()
            : Zone.root.run(() => File(path)),
      );
      expect(stuck.existsSync(), isTrue);
      expect(messages(), ["newer"]);
    });

    test("a line can be read before the file is closed", () {
      final LogFile file = LogFile.open(dir, writer: "app")..add(entry("one"));
      expect(named("app.current.a.log").readAsStringSync(), contains("one"));
      file.close();
    });

    test("a run marked clean says so; running again unmarks it", () {
      LogFile.open(dir, writer: "app")
        ..add(entry("one"))
        ..markClean()
        ..close();
      LogFile.open(dir, writer: "app")
        ..add(entry("two"))
        ..markClean()
        ..markRunning()
        ..close();
      expect(previous()!.endedCleanly, isTrue);
      LogFile.open(dir, writer: "app").close();
      expect(messages(), ["two"]);
      expect(previous()!.endedCleanly, isFalse);
    });

    test("a clean mark outlives the lines around it", () {
      final LogFile file = LogFile.open(dir, writer: "app", maxBytes: 2000)
        ..markClean();
      for (int i = 0; i < 100; i++) {
        file.add(entry("line $i"));
      }
      file.close();
      LogFile.open(dir, writer: "app").close();
      expect(previous()!.endedCleanly, isTrue);
    });

    test("only this run and the one before are kept", () {
      run(["first"]);
      run(["second"]);
      run(["third"]);
      expect(messages(), ["second"]);
      expect(names(), {
        "app.lock",
        "app.current.a.log",
        "app.previous.a.log",
      });
      expect(
        [for (final String name in names()) named(name).readAsStringSync()],
        everyElement(isNot(contains("first"))),
      );
    });

    test("a run that wrote nothing does not displace the one before", () {
      run(["crashed"]);
      run([]);
      run([]);
      LogFile.open(dir, writer: "app").close();
      expect(messages(), ["crashed"]);
    });

    test("there is no previous run at first, nor without a folder", () {
      expect(previous(), isNull);
      run(["one"]);
      expect(previous(), isNull);
      expect(
        LogFile.previousRun(Directory("${dir.path}/none"), writer: "app"),
        isNull,
      );
    });

    test("older and unknown files in the folder are deleted", () {
      run(["behind"], writer: "background");
      for (final String name in [
        "app.7.a.log",
        "junk.txt",
        "amped.log",
        "application.log",
      ]) {
        named(name).writeAsStringSync("old");
      }
      LogFile.open(dir, writer: "app").close();
      expect(names(), {
        "app.lock",
        "app.current.a.log",
        "background.lock",
        "background.current.a.log",
      });
    });

    test("another writer does not displace the app's runs", () {
      run(["one"]);
      run(["two"]);
      for (int i = 0; i < 3; i++) {
        run(["behind $i"], writer: "background");
      }
      expect(messages(), ["one"]);
      expect(messages(writer: "background"), ["behind 1"]);
      expect(named("app.current.a.log").readAsStringSync(), contains("two"));
    });

    test("a writer must be a known one", () {
      expect(
        () => LogFile.open(dir, writer: "other"),
        throwsArgumentError,
      );
    });

    test("over the cap, the newest lines survive", () {
      for (final int count in [30, 37, 100]) {
        final LogFile file = LogFile.open(dir, writer: "app", maxBytes: 2000);
        for (int i = 0; i < count; i++) {
          file.add(entry("line $i ü"));
        }
        file.close();
        final int size = [
          for (final String name in names())
            if (name.startsWith("app.current")) named(name).lengthSync(),
        ].fold(0, (sum, length) => sum + length);
        expect(size, lessThanOrEqualTo(2000));

        LogFile.open(dir, writer: "app").close();
        final List<String> kept = messages()!;
        expect(kept.length, greaterThan(10));
        expect(kept, [
          for (int i = count - kept.length; i < count; i++) "line $i ü",
        ]);
      }
    });

    test("an entry larger than the file is cut, and the rest stays", () {
      final LogFile file = LogFile.open(dir, writer: "app", maxBytes: 40000)
        ..add(entry("before"))
        ..add(
          LogEntry(
            time: DateTime(2026),
            level: "error",
            message: "huge",
            metadata: {"module": "M", "error": "start${"x" * 50000}"},
            stackTrace: "#0 top\n${"y" * 50000}",
          ),
        )
        ..add(entry("after"));
      file.close();
      LogFile.open(dir, writer: "app").close();
      expect(messages(), ["before", "huge", "after"]);
      final LogEntry huge = previous()!.entries[1];
      expect(huge.metadata["module"], "M");
      expect(huge.metadata["error"], startsWith("start"));
      expect(huge.stackTrace, startsWith("#0 top"));
    });

    test("huge entries do not push the others out", () {
      final LogFile file = LogFile.open(dir, writer: "app")
        ..add(entry("before"));
      for (int i = 0; i < 4; i++) {
        file.add(
          LogEntry(
            time: DateTime(2026),
            level: "error",
            message: "huge",
            metadata: {
              "error": "x" * 900000,
              "list": Iterable<String>.generate(1 << 40, (i) => "item $i"),
              "module": "M",
            },
            stackTrace: "y" * 900000,
          ),
        );
      }
      file.close();
      LogFile.open(dir, writer: "app").close();
      expect(messages(), ["before", "huge", "huge", "huge", "huge"]);
      final LogEntry huge = previous()!.entries.last;
      expect(huge.metadata["error"], hasLength(32 * 1024 + 1));
      expect(huge.metadata["list"], containsAllInOrder(["item 0", "item 1"]));
      expect(huge.metadata["module"], "M");
      expect(named("app.previous.a.log").lengthSync(), lessThan(1000000));
    });

    test("a half-written last line is skipped", () {
      run(["one"]);
      // The last byte is the first of a two-byte letter.
      named("app.current.a.log").writeAsBytesSync([
        ...utf8.encode('{"t":"'),
        0xc3,
      ], mode: FileMode.append);
      LogFile.open(dir, writer: "app").close();
      expect(messages(), ["one"]);
      expect(previous()!.endedCleanly, isFalse);
    });

    group("a start that died while it moved the files", () {
      /// Leaves a full run in both halves, and what it kept.
      List<String> fillBoth() {
        final LogFile file = LogFile.open(dir, writer: "app", maxBytes: 2000);
        for (int i = 0; i < 20; i++) {
          file.add(entry("line $i"));
        }
        file.close();
        expect(
          names(),
          containsAll(["app.current.a.log", "app.current.b.log"]),
        );
        return [
          for (int i = 0; i < 20; i++)
            if ([
              "app.current.a.log",
              "app.current.b.log",
            ].any(
              (name) => named(name).readAsStringSync().contains('line $i"'),
            ))
              "line $i",
        ];
      }

      test("after the first half loses nothing", () {
        run(["older"]);
        final List<String> kept = fillBoth();
        named("app.current.a.log").renameSync(
          named("app.previous.a.log").path,
        );
        LogFile.open(dir, writer: "app").close();
        expect(messages(), kept);
      });

      test("before it wrote anything loses nothing", () {
        final List<String> kept = fillBoth();
        for (int i = 0; i < 3; i++) {
          LogFile.open(dir, writer: "app").close();
          expect(messages(), kept);
        }
      });

      test("once it had started the first half over loses only that", () {
        fillBoth();
        // As the second half fills: the first is emptied before it is written.
        final File first = named("app.current.a.log");
        final File second = named("app.current.b.log");
        final int left = second.readAsLinesSync().length - 1;
        first.writeAsStringSync("");
        LogFile.open(dir, writer: "app").close();
        expect(messages(), hasLength(left));
      });

      test("before the older run's second half went does not mix them", () {
        fillBoth();
        run(["newer"]);
        named("app.current.a.log").renameSync(
          named("app.previous.a.log").path,
        );
        LogFile.open(dir, writer: "app").close();
        expect(messages(), ["newer"]);
      });
    });
  });

  group("FileLog", () {
    FileLog open() => FileLog.open(dir, writer: "app", now: DateTime.now).value;

    test("a folder that cannot be written is an error, not a throw", () {
      final File taken = named("taken")..createSync();
      final result = FileLog.open(
        Directory(taken.path),
        writer: "app",
        now: DateTime.now,
      );
      expect(result.isFailure, isTrue);
      expect(result.error, isA<AppError>());
    });

    test("an open that fails leaves the log that is open in use", () {
      final FileLog log = open()..add(entry("before"));
      final Directory blocker = Directory("${dir.path}/app.previous.a.log")
        ..createSync();
      expect(
        FileLog.open(dir, writer: "app", now: DateTime.now).isFailure,
        isTrue,
      );
      log
        ..add(entry("after"))
        ..close();

      blocker.deleteSync();
      open().close();
      expect(messages(), ["before", "after"]);
    });

    test("writes every level, with when, where and why", () {
      final FileLog log = open();
      for (final Level level in [Level.trace, Level.debug, Level.fatal]) {
        log.log(level.name, level: level);
      }
      log
        ..log(
          "failed",
          level: Level.error,
          metadata: {
            "timestamp": "2026-02-03T04:05:06.000",
            "module": "M",
          },
          stackTrace: StackTrace.fromString("#0 here"),
          extra: "why",
        )
        ..close();
      open().close();

      final List<LogEntry> entries = previous()!.entries;
      expect(
        [for (final LogEntry entry in entries) entry.level],
        ["trace", "debug", "fatal", "error"],
      );
      expect(entries.last.time, DateTime(2026, 2, 3, 4, 5, 6));
      expect(entries.last.metadata, {"module": "M", "error": "why"});
      expect(entries.last.stackTrace, "#0 here");
    });

    test("marks reach the file", () {
      open()
        ..log("one")
        ..markClean()
        ..close();
      open()
        ..log("two")
        ..markClean()
        ..markRunning()
        ..close();
      expect(previous()!.endedCleanly, isTrue);
      open().close();
      expect(previous()!.endedCleanly, isFalse);
    });

    test("a write that fails stops the file, not the app", () async {
      final FileLog log = open();
      final MemoryInterface memory = MemoryInterface(
        now: DateTime.now,
        maxCharacters: 1 << 30,
      );
      await Arcane.logger.registerInterface(log);
      await Arcane.logger.registerInterface(memory);
      Arcane.log("before");
      // The second half cannot be opened once the first is full.
      final Directory blocker = Directory("${dir.path}/app.current.b.log")
        ..createSync();
      for (int i = 0; i < 60; i++) {
        Arcane.log("large", metadata: {"text": "x" * 30000});
      }
      // It stays stopped, even when there is room again.
      blocker.deleteSync();
      Arcane.log("after");
      log
        ..markClean()
        ..markRunning()
        ..close();

      expect("large".allMatches(memory.text), hasLength(60));
      expect(memory.text, contains("after"));
      expect(names(), {"app.lock", "app.current.a.log"});
      open().close();
      expect(messages()!.first, "before");
      expect(messages(), hasLength(inInclusiveRange(20, 40)));
      expect(messages(), isNot(contains("after")));
    });

    test("a cut does not split a character in two", () {
      const int length = LogEntry.maxLength;
      final LogEntry cut = LogEntry(
        time: DateTime(2026),
        level: "debug",
        message: "x${"🎵" * length}",
        metadata: {"a": "x${"🎵" * length}"},
      ).cut(length);
      expect(cut.message, "x${"🎵" * (length ~/ 2 - 1)}…");
      expect(cut.metadata["a"], cut.message);
    });

    test("metadata that contains itself is cut", () {
      final Map<String, Object?> circle = {"count": 1};
      circle["self"] = circle;
      open()
        ..log("circle", metadata: circle)
        ..log("next")
        ..close();
      open().close();
      expect(messages(), ["circle", "next"]);
      expect(previous()!.entries.first.metadata["count"], 1);
    });

    test("an entry that cannot be written as text is left out", () {
      open()
        ..log("no text", metadata: {"value": _Unprintable()})
        ..log("next")
        ..close();
      open().close();
      expect(messages(), ["next"]);
    });
  });
}

class _Unprintable {
  @override
  String toString() => throw StateError("no text");
}

/// A file that is there and stays there, as one that another program holds
/// does on Windows.
class _Undeletable extends Fake implements File {
  @override
  bool existsSync() => true;

  @override
  void deleteSync({bool recursive = false}) =>
      throw const FileSystemException("in use");

  @override
  RandomAccessFile openSync({FileMode mode = FileMode.read}) =>
      throw const FileSystemException("in use");
}
