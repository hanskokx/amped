import "dart:async";
import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:flutter_test/flutter_test.dart";

class _RefusedException implements Exception {}

void main() {
  errorTypes();
  test("guard returns the value of a call that works", () async {
    final result = await guard(() async => 3);

    expect(result.isSuccess, isTrue);
    expect(result.value, 3);
  });

  test("guard turns network exceptions into a NetworkError", () async {
    for (final exception in <Exception>[
      const SocketException("unreachable"),
      const HandshakeException("bad certificate"),
      const HttpException("bad status"),
      TimeoutException("too slow"),
    ]) {
      final result = await guard<int>(() async => throw exception);

      expect(result.isFailure, isTrue, reason: "$exception");
      expect(result.error, isA<NetworkError>(), reason: "$exception");
      expect(result.error.cause, same(exception));
    }
  });

  test("guard turns any other exception into an UnexpectedError", () async {
    final result = await guard<int>(() async => throw const FormatException());

    expect(result.error, isA<UnexpectedError>());
  });

  test("guard lets the API map its own exceptions first", () async {
    final result = await guard<int>(
      () async => throw _RefusedException(),
      map: (exception) =>
          exception is _RefusedException ? const AuthError("refused") : null,
    );

    expect(result.error, isA<AuthError>());
    expect(result.error.message, "refused");
  });

  test("guard does not catch errors, which are bugs", () {
    expect(
      guard<int>(() async => throw StateError("bug")),
      throwsStateError,
    );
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
