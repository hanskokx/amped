// The first resolution reads the whole SDK, which a busy machine can take
// more than the default 30 seconds over.
@Timeout(Duration(minutes: 3))
library;

import "package:flutter_test/flutter_test.dart";

import "code_rules_fixture.dart";

void main() {
  tearDownAll(disposeFixtures);

  group("throw", () {
    test("an exception is found, however it is thrown", () async {
      expect(
        await rulesAt(
          "void a() => throw const FormatException();\n"
          'void b() => throw Exception("b");\n'
          "void c(Object d) => throw d;\n"
          "void e() => Error.throwWithStackTrace(\n"
          "  const FormatException(), StackTrace.current);",
        ),
        ["throw", "throw", "throw", "throw"],
      );
    });

    test("an exception given to a future is found", () async {
      expect(
        await rulesAt(
          "Future<int> a() => Future.error(const FormatException());\n"
          "Future<int> b() => .error(const FormatException());\n"
          "void c(Completer<int> d) =>\n"
          "  d.completeError(const FormatException());\n"
          "void e(Completer<int> f, SocketException g) => f.completeError(g);",
        ),
        ["throw", "throw", "throw", "throw"],
      );
    });

    test("a bug, or an error passed on, given to a future is not", () async {
      expect(
        await rulesAt(
          'Future<int> a() => Future.error(StateError("a"));\n'
          "void b(Completer<int> c, Object d) => c.completeError(d);\n"
          'void e(Completer<int> f) => f.completeError(ArgumentError("e"));',
        ),
        isEmpty,
      );
    });

    test("a bug or a rethrow is not found", () async {
      expect(
        await rulesAt(
          'void a() => throw StateError("a");\n'
          "void b(int c) => throw ArgumentError.value(c);\n"
          "void d() => Error.throwWithStackTrace(\n"
          '  StateError("d"), StackTrace.current);\n'
          "FutureResult<int, AppError> e() async {\n"
          "  try { return const Result.ok(1); } on Exception { rethrow; }\n}",
        ),
        isEmpty,
      );
    });
  });

  group("catch", () {
    test("one in a function that returns no Result is found", () async {
      expect(
        await rulesAt(
          "Future<void> a() async { try {} catch (_) {} }\n"
          "int b() { try { return 1; } on FormatException { return 0; } }\n"
          "_Fixture() { try {} catch (_) {} }\n"
          "Future<void> c(Future<void> d) => d.catchError((_) {});",
        ),
        ["catch", "catch", "catch", "catch"],
      );
    });

    test("one in a function that returns a Result is not", () async {
      expect(
        await rulesAt(
          "FutureResult<int, Object> a() async {\n"
          "  try { return const Result.ok(1); }\n"
          "  catch (e) { return Result.error(e); }\n}\n"
          "Result<int, Object> b() {\n"
          "  try { return const Result.ok(1); }\n"
          "  catch (e) { return Result.error(e); }\n}",
        ),
        isEmpty,
      );
    });

    test("the function is the closure around it, not the method", () async {
      expect(
        await rulesAt(
          "Result<int, Object> a(void Function(void Function()) run) {\n"
          "  run(() { try {} catch (_) {} });\n"
          "  return const Result.ok(1);\n}",
        ),
        ["catch"],
      );
    });

    test("a future's or a stream's error handler is found", () async {
      expect(
        await rulesAt(
          "Future<void> a(Future<int> b) =>\n"
          "  b.then((_) {}, onError: (Object _) {});\n"
          "Stream<int> c(Stream<int> d) => d.handleError((Object _) {});",
        ),
        ["catch", "catch"],
      );
    });

    test("one that makes a Result is not, nor a listener's", () async {
      expect(
        await rulesAt(
          "FutureResult<int, Object> a(Future<int> b) => b.then(\n"
          "  Result.ok, onError: (Object e) => Result<int, Object>.error(e));\n"
          "Future<void> c(Future<int> d) async {\n"
          "  final result = await d.then<Result<int, Object>>(\n"
          "    Result.ok, onError: (Object e) => Result<int, Object>.error(e));\n"
          "  result.match(onSuccess: (_) {}, onError: (_, _) {});\n}\n"
          "Stream<Result<int, Object>> f(Stream<Result<int, Object>> g) =>\n"
          "  g.handleError((Object _) {});\n"
          "Object h(Stream<int> i) => i.listen((_) {}, onError: (_) {});\n"
          "Future<void> j(Future<int> k) => k.then((_) {});",
        ),
        isEmpty,
      );
    });

    test("finally alone is not found", () async {
      expect(await rulesAt("void a() { try {} finally {} }"), isEmpty);
    });
  });

  group("discarded-result", () {
    const save =
        "FutureResult<void, AppError> save() async => const Result.ok(null);\n"
        "Result<void, AppError> load() => const Result.ok(null);\n"
        "void run(void Function() callback) {}\n";

    for (final code in [
      "void a() { save(); }",
      "void a() { load(); }",
      "Future<void> a() async { await save(); }",
      "void a() { unawaited(save()); }",
      "void a() { save().ignore(); }",
      "void a() { this..load(); }",
      "void a() => load();",
      "Future<void> a() => save();",
      "Future<void> a() async => await save();",
      "void a() { run(() => load()); }",
      "void a() { run(() { load(); }); }",
      "void a() { run(load); }",
      "void a() { final _ = load(); }",
      "Future<void> a() async { final _ = await save(); }",
      "Future<void> a() => save().then((_) {});",
      "Future<void> a() => save().then((result) { load; });",
      "Future<void> a() async { await Future.wait([save(), save()]); }",
      "Future<void> a() async { await (save(), save()).wait; }",
    ]) {
      test("$code is found", () async {
        expect(await rulesAt("$save$code"), ["discarded-result"]);
      });
    }

    test("one that is handled, kept or returned is not", () async {
      expect(
        await rulesAt(
          "${save}Object? kept;\n"
          "Future<void> a() async {\n"
          "  (await save()).fold(onSuccess: (_) {}, onError: (_, _) {});\n"
          "  await save().match(onSuccess: (_) {}, onError: (_, _) {});\n"
          "  kept = await save();\n"
          "  final result = await save();\n"
          "  if (result.isFailure) kept = result.error;\n}\n"
          "FutureResult<void, AppError> b() => save();\n"
          "Future<void> d() => save().then((result) { kept = result; });\n"
          "Future<void> e(Future<int> f) => f.then((_) {});\n"
          "Future<void> g(Future<int> h) async { final _ = await h; }\n"
          "void c() { run(() { kept = load(); }); }",
        ),
        isEmpty,
      );
    });

    test("another package's or the file's own Result is not", () async {
      expect(
        await rulesIn(
          "/// A.\nclass _Result {}\n"
          "/// B.\nclass _B { _Result a() => _Result(); void b() { a(); } }",
        ),
        isEmpty,
      );
    });
  });
}
