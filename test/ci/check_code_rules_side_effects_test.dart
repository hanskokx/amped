// The first resolution reads the whole SDK, which a busy machine can take
// more than the default 30 seconds over.
@Timeout(Duration(minutes: 3))
library;

import "package:flutter_test/flutter_test.dart";

import "../../tool/ci/check_code_rules.dart";
import "code_rules_fixture.dart";

void main() {
  tearDownAll(disposeFixtures);

  /// Each breaks the rule once.
  const lookups = <String, String>{
    "a platform folder": "Object a() => getTemporaryDirectory();",
    "a platform folder, passed on":
        "Future<Directory> Function() a() => getApplicationSupportDirectory;",
    "the system's temporary folder": "Object a() => Directory.systemTemp;",
    "the working folder": "Object a() => Directory.current;",
    "the app's folders": "Object a() => AppDirectories.resolve();",
    "the injector": "Object a() => Injector.instance<String>();",
    "a singleton": "Object? a() => _Fixture.shared;\nstatic _Fixture? shared;",
    "a service's I": "Object? a() => _Fixture.I;\nstatic _Fixture? I;",
    "setting a singleton":
        "void a() => _Fixture.shared = this;\nstatic _Fixture? shared;",
    "the system": "bool a() => Platform.isMacOS;",
    "the environment": "Object a() => Platform.environment;",
    "the system, from Flutter": "Object a() => defaultTargetPlatform;",
    "the system, from amped_core": "Object a() => HostPlatform.current();",
    "the app's version": "Object a() => PackageInfo.fromPlatform();",
    "the settings": "Object a() => SharedPreferences.getInstance();",
    "the settings, read each time": "Object a() => SharedPreferencesAsync();",
    "the device": "Object a() => DeviceInfoPlugin();",
    "the clock": "Object a() => DateTime.now();",
    "the clock, in UTC": "Object a() => DateTime.timestamp();",
    "the clock, as a dot shorthand": "DateTime a() => .now();",
    "the clock, passed on": "DateTime Function() a() => DateTime.now;",
    "a random source": "Object a() => Random();",
    "a secure random source": "Object a() => Random.secure();",
    "an order made up": "void a(List<int> b) => b.shuffle();",
  };

  group("side-effect", () {
    for (final MapEntry(key: what, value: code) in lookups.entries) {
      test("$what is found", () async {
        expect(await rulesAt(code), ["side-effect"]);
      });
    }

    test("none of them is found in a composition root", () async {
      for (final code in lookups.values) {
        expect(
          await rulesAt(code, path: compositionRoots.first),
          isEmpty,
          reason: code,
        );
      }
    });

    test("main is a composition root wherever it is, its file not", () async {
      expect(
        await rulesIn(
          "void main() { DateTime.now(); }\nvoid a() { DateTime.now(); }",
        ),
        ["top-level", "side-effect"],
      );
    });

    test("the packages that own a platform may ask about it only", () async {
      for (final path in [
        "packages/core/amped_platform_ui/lib/a.dart",
        "packages/core/window_dock/lib/a.dart",
      ]) {
        expect(
          await rulesAt(
            "bool a() => Platform.isMacOS;\n"
            "Object b() => defaultTargetPlatform;\n"
            "Object c() => HostPlatform.current();",
            path: path,
          ),
          isEmpty,
          reason: path,
        );
        expect(
          await rulesAt("Object a() => DateTime.now();", path: path),
          ["side-effect"],
          reason: path,
        );
      }
    });

    test("what is the same everywhere or passed in is not found", () async {
      expect(
        await rulesAt(
          "/// Not [DateTime.now] or [Platform.isMacOS].\n"
          "String a() => Platform.pathSeparator;\n"
          "Object b(int seed) => Random(seed);\n"
          "void c(List<int> d, Random e) => d.shuffle(e);\n"
          "Object f(DateTime Function() now) => now();\n"
          "Object g() => DateTime(2026);\n"
          "Object k(SharedPreferencesAsync l) => l.getKeys();\n"
          "Object m(PackageInfo n, DeviceInfoPlugin o) => (n.version, o);\n"
          "Object h() => Directory('a');\n"
          "Object i(HostPlatform j) => j == HostPlatform.macos;",
        ),
        isEmpty,
      );
    });

    test("Flutter's own bindings are not found", () async {
      expect(
        await rulesAt("Object a() => WidgetsBinding.instance;"),
        isEmpty,
      );
    });

    test("an enum's value called shared is not found", () async {
      expect(
        await rulesIn(
          "/// A.\nenum _A { shared, own }\n"
          "/// B.\nclass _B { Object a() => _A.shared; }",
        ),
        isEmpty,
      );
    });
  });
}
