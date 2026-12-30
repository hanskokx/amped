import "dart:async";
import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:arcane_framework/arcane_framework.dart";
import "package:flutter_test/flutter_test.dart";

class _RefusedException implements Exception {}

/// Keeps what was logged, one line per part, as the console would show it.
class _Memory extends LoggingInterface {
  final List<String> lines = [];
  StackTrace? trace;
  Map<String, Object?>? last;

  String get text => lines.join("\n");

  @override
  void log(
    String message, {
    Map<String, Object?>? metadata,
    Level? level,
    StackTrace? stackTrace,
    Object? extra,
  }) {
    trace = stackTrace;
    lines.addAll([
      level!.name.toUpperCase(),
      "[${metadata!["module"]}][${metadata["method"]}] $message",
      '"error": "${metadata["error"]}"',
    ]);
    last = metadata;
  }
}

void main() {
  late _Memory memory;

  setUp(() async {
    Arcane.logger.reset();
    memory = _Memory();
    await Arcane.logger.registerInterface(memory);
  });

  tearDown(Arcane.logger.reset);

  errorTypes();
  logging(() => memory);
  test("Guard.run returns the value of a call that works", () async {
    final result = await Guard.run(
      () async => 3,
      module: "M",
      method: "m",
    );

    expect(result.isSuccess, isTrue);
    expect(result.value, 3);
  });

  test("Guard.run turns network exceptions into a NetworkError", () async {
    for (final exception in <Exception>[
      const SocketException("unreachable"),
      const HandshakeException("bad certificate"),
      const HttpException("bad status"),
      TimeoutException("too slow"),
    ]) {
      final result = await Guard.run<int>(
        () async => throw exception,
        module: "M",
        method: "m",
      );

      expect(result.isFailure, isTrue, reason: "$exception");
      expect(result.error, isA<NetworkError>(), reason: "$exception");
      expect(result.error.cause, same(exception));
    }
  });

  test("Guard.run turns any other exception into an UnexpectedError", () async {
    final result = await Guard.run<int>(
      () async => throw const FormatException(),
      module: "M",
      method: "m",
    );

    expect(result.error, isA<UnexpectedError>());
  });

  test("Guard.run lets the API map its own exceptions first", () async {
    final result = await Guard.run<int>(
      () async => throw _RefusedException(),
      map: (exception) =>
          exception is _RefusedException ? const AuthError("refused") : null,
      module: "M",
      method: "m",
    );

    expect(result.error, isA<AuthError>());
    expect(result.error.message, "refused");
  });

  test("Guard.run does not catch errors, which are bugs", () {
    expect(
      Guard.run<int>(
        () async => throw StateError("bug"),
        module: "M",
        method: "m",
      ),
      throwsStateError,
    );
  });
}

void logging(_Memory Function() memory) {
  test("a caught exception is logged once, with a constant message", () async {
    await Guard.run<int>(
      () async => throw const FormatException("bad 42"),
      module: "M",
      method: "m",
    );

    expect("A call failed".allMatches(memory().text), hasLength(1));
    expect(memory().text, contains("[M][m] A call failed"));
    expect(memory().text, contains('"error": "FormatException: bad 42"'));
    expect(memory().text, contains("WARNING"));
    expect(memory().trace, isNotNull);
  });

  test("a call that works logs nothing", () async {
    await Guard.run(() async => 3, module: "M", method: "m");
    Guard.sync(() => 3, module: "M", method: "m");
    await Guard.typed<int, String>(
      () async => 3,
      map: (_) => "mine",
      module: "M",
      method: "m",
    );

    expect(memory().lines, isEmpty);
  });

  test("the caller's metadata goes beside the error, not over it", () async {
    const metadata = {"path": "/json/tags", "error": "mine"};
    Future<void> check(Future<Object?> Function() call) async {
      memory().last = null;
      await call();
      expect(memory().last, containsPair("path", "/json/tags"));
      expect(memory().last, containsPair("error", "Exception: x"));
    }

    await check(
      () => Guard.run<int>(
        () async => throw Exception("x"),
        module: "M",
        method: "m",
        metadata: metadata,
      ),
    );
    await check(
      () async => Guard.sync<int>(
        () => throw Exception("x"),
        module: "M",
        method: "m",
        metadata: metadata,
      ),
    );
    await check(
      () => Guard.typed<int, String>(
        () async => throw Exception("x"),
        map: (_) => "mine",
        module: "M",
        method: "m",
        metadata: metadata,
      ),
    );
  });

  test("a cancellation is logged as debug", () async {
    await Guard.run<int>(
      () async => throw Exception("x"),
      map: (_) => const CancelledError("stopped"),
      module: "M",
      method: "m",
    );

    expect(memory().text, contains("DEBUG"));
    expect(memory().text, isNot(contains("WARNING")));
  });

  test("Guard.typed gives the caller's error type", () async {
    final result = await Guard.typed<int, String>(
      () async => throw Exception("x"),
      map: (_) => "mine",
      module: "M",
      method: "m",
    );

    expect(result.error, "mine");
    expect(memory().text, contains("[M][m] A call failed"));
    expect(memory().text, contains("WARNING"));
  });

  test("Guard.sync gives a value, or the error it caught and logged", () {
    expect(Guard.sync(() => 3, module: "M", method: "m").value, 3);

    final failed = Guard.sync<int>(
      () => throw const FormatException(),
      module: "M",
      method: "m",
    );

    expect(failed.error, isA<UnexpectedError>());
    expect(memory().text, contains("[M][m] A call failed"));
  });

  test("Guard.sync does not catch errors, and maps first", () {
    expect(
      () => Guard.sync<int>(
        () => throw StateError("bug"),
        module: "M",
        method: "m",
      ),
      throwsStateError,
    );
    final refused = Guard.sync<int>(
      () => throw _RefusedException(),
      map: (_) => const AuthError("refused"),
      module: "M",
      method: "m",
    );

    expect(refused.error, isA<AuthError>());
  });
}

void errorTypes() {
  test("each error keeps its message and cause", () {
    final cause = Exception("x");
    final errors = <AppError>[
      NetworkError("a", cause: cause),
      AuthError("b", cause: cause),
      NotFoundError("c", cause: cause),
      CancelledError("d", cause: cause),
      UnexpectedError("e", cause: cause),
    ];
    expect(errors.map((e) => e.message), ["a", "b", "c", "d", "e"]);
    expect(errors.every((e) => e.cause == cause), isTrue);
    expect(const AuthError("n").cause, isNull);
  });
}
