// The first resolution reads the whole SDK, which a busy machine can take
// more than the default 30 seconds over.
@Timeout(Duration(minutes: 3))
library;

import "dart:io";

import "package:analyzer/dart/analysis/analysis_context_collection.dart";
import "package:analyzer/dart/analysis/results.dart";
import "package:analyzer/file_system/overlay_file_system.dart";
import "package:analyzer/file_system/physical_file_system.dart";
import "package:flutter_test/flutter_test.dart";

import "../../tool/ci/check_platform_widgets.dart";

final String _path =
    "${Directory.current.path}/lib/platform_widgets_fixture.dart";

final _files = OverlayResourceProvider(PhysicalResourceProvider.INSTANCE);

/// Shared, as reading the SDK and the design library takes seconds each time.
final AnalysisContextCollection _collection = AnalysisContextCollection(
  includedPaths: [_path],
  resourceProvider: _files,
  // Under `flutter test` the running executable is not in a Dart SDK.
  sdkPath: "${Platform.environment["FLUTTER_ROOT"]}/bin/cache/dart-sdk",
);

int _stamp = 0;

/// The findings in [body], resolved as a file of the application that does not
/// exist on disk.
Future<List<Finding>> findingsIn(String body) async {
  _files.setOverlay(
    _path,
    content:
        'import "package:material_ui/material_ui.dart";\n'
        "$body",
    modificationStamp: _stamp++,
  );
  final context = _collection.contextFor(_path);
  context.changeFile(_path);
  await context.applyPendingFileChanges();
  final result = await context.currentSession.getResolvedUnit(_path);
  return check("lib/fixture.dart", result as ResolvedUnitResult);
}

Future<List<String>> controlsIn(String body) async => [
  for (final finding in await findingsIn(body)) finding.control,
];

void main() {
  tearDownAll(() => _collection.dispose());

  group("what is reported", () {
    test("a design library's widget, const or not, by its class", () async {
      expect(
        await controlsIn(
          "const a = Card();\n"
          "Object b() => TextButton.icon( "
          "onPressed: null, icon: const SizedBox(), label: const SizedBox());",
        ),
        ["Card", "TextButton"],
      );
    });

    test("Flutter's Icon, which the package draws as a glyph", () async {
      expect(await controlsIn("const a = Icon(null);"), ["Icon"]);
    });

    test("a design library's function that shows something", () async {
      expect(
        await controlsIn(
          "void f(BuildContext c) => "
          "showDialog<void>(context: c, builder: (_) => const SizedBox());",
        ),
        ["showDialog"],
      );
    });

    test("not Flutter's layout widgets", () async {
      expect(
        await controlsIn(
          "const a = Padding(padding: EdgeInsets.zero, child: SizedBox());",
        ),
        isEmpty,
      );
    });

    test("not a style, a value or a lookup", () async {
      expect(
        await controlsIn(
          "Object f(BuildContext c) => "
                  "(TextButton.styleFrom(), const ThemeData.raw, Theme.of(c));"
              .replaceFirst("const ThemeData.raw", "Colors.red"),
        ),
        isEmpty,
      );
    });

    test("not a class of our own with a control's name", () async {
      expect(await controlsIn("class Chip2 {}\nfinal a = Chip2();"), isEmpty);
    });

    test("with the line it is on", () async {
      final found = await findingsIn("\nconst a = Card();");
      expect(found.single.line, 3);
      expect(found.single.path, "lib/fixture.dart");
    });
  });

  group("the allowance comment", () {
    test("lets the control below it through", () async {
      expect(
        await controlsIn(
          "// platform-widget: allowed (drawn to match the skin)\n"
          "const a = Card();",
        ),
        isEmpty,
      );
    });

    test("needs a reason", () async {
      expect(
        await controlsIn(
          "// platform-widget: allowed\n"
          "const a = Card();",
        ),
        ["Card"],
      );
    });
  });

  test("only the package itself is not checked", () {
    expect(isExempt("packages/core/amped_platform_ui/lib/a.dart"), isTrue);
    expect(isExempt("packages/core/amped_shared_ui/lib/a.dart"), isFalse);
    expect(
      isExempt("packages/feature/amped_skin_studio/lib/a.dart"),
      isFalse,
    );
    expect(isExempt("packages/feature/amped_skins/lib/a.dart"), isFalse);
    expect(isExempt("lib/src/mobile/a.dart"), isFalse);
  });

  group("the baseline", () {
    const card = (path: "lib/a.dart", control: "Card");
    const icon = (path: "lib/a.dart", control: "Icon");

    test("counts the findings of each file and control", () {
      expect(
        counts(const [
          Finding("lib/a.dart", 1, "Card"),
          Finding("lib/a.dart", 2, "Card"),
          Finding("lib/a.dart", 3, "Icon"),
        ]),
        {card: 2, icon: 1},
      );
    });

    test("reads back what it writes, sorted, without its comments", () {
      final text = formatBaseline({icon: 1, card: 2});
      expect(text, contains("lib/a.dart Card 2\nlib/a.dart Icon 1\n"));
      expect(parseBaseline(text), {card: 2, icon: 1});
    });

    test("holds when the counts match", () {
      expect(compare({card: 2}, {card: 2}), isEmpty);
    });

    test("fails on more uses than listed, naming the replacement", () {
      final errors = compare({card: 2}, {card: 1});
      expect(errors.single, contains("lib/a.dart"));
      expect(errors.single, contains("PlatformCard"));
    });

    test("asks for a new widget when the package has none", () {
      final errors = compare({(path: "lib/a.dart", control: "Stepper"): 1}, {});
      expect(errors.single, contains("add one to amped_platform_ui"));
    });

    test("fails on fewer uses than listed, so the list shrinks", () {
      expect(compare({card: 1}, {card: 2}).single, contains("--update"));
      expect(compare({}, {card: 2}).single, contains("--update"));
    });

    test("an update lowers counts and drops what is gone", () {
      expect(shrink({card: 1}, {card: 2, icon: 1}), {card: 1});
    });

    test("an update never raises a count or adds an entry", () {
      expect(shrink({card: 3, icon: 1}, {card: 2}), {card: 2});
    });
  });
}
