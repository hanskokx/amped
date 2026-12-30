import "dart:convert";
import "dart:io";

import "../../tool/ci/code_rules/rule.dart";
import "../../tool/ci/unused_code.dart";

/// The converted package of the fixture.
const String one = "packages/core/one";

/// The package beside it, which is not converted.
const String two = "packages/feature/two";

const String _pubspec =
    "name: one\n"
    "dependencies:\n"
    "  meta: ^1.0.0\n";

/// What `one` needs for its own files and dependency to count as used.
const String _imports =
    'import "package:one/one.dart";\nimport "package:one/src/code.dart";\n';

/// The findings in a workspace of two packages, of which `one` is converted.
///
/// [code] is `one/lib/src/code.dart`, which `one/lib/one.dart` exports.
/// [use] is the body of `two/lib/main.dart`, which imports both, and [files]
/// are more files by their path, which replace those of the same path.
Future<List<Finding>> findingsIn(
  String code, {
  String use = "void main() {}",
  Map<String, String> files = const <String, String>{},
  Set<String> converted = const <String>{one},
}) async {
  final temporary = Directory(
    Directory.systemTemp
        .createTempSync("unused_code")
        .resolveSymbolicLinksSync(),
  );
  try {
    final root = Directory("${temporary.path}/workspace");
    final all = <String, String>{
      "workspace/pubspec.yaml": "name: app\n",
      "workspace/.dart_tool/package_config.json": jsonEncode({
        "configVersion": 2,
        "packages": [
          for (final (name, uri) in const [
            ("app", "../"),
            ("one", "../$one"),
            ("two", "../$two"),
            ("meta", "../../meta"),
          ])
            {
              "name": name,
              "rootUri": uri,
              "packageUri": "lib/",
              "languageVersion": "3.10",
            },
        ],
      }),
      "workspace/$one/pubspec.yaml": _pubspec,
      "workspace/$one/lib/one.dart": 'export "src/code.dart";\n',
      "workspace/$one/lib/src/code.dart":
          'import "package:meta/meta.dart";\n$code',
      "workspace/$two/pubspec.yaml": "name: two\n",
      "workspace/$two/lib/main.dart": "$_imports$use",
      "meta/lib/meta.dart":
          "const Object visibleForTesting = _VisibleForTesting();\n"
          "class _VisibleForTesting { const _VisibleForTesting(); }\n"
          "abstract class Outside { void outside(); }\n",
      for (final MapEntry(:key, :value) in files.entries)
        "workspace/$key": value,
    };
    for (final MapEntry(key: path, value: content) in all.entries) {
      File("${temporary.path}/$path")
        ..createSync(recursive: true)
        ..writeAsStringSync(content);
    }
    return await UnusedCode(
      // Under `flutter test` the running executable is not in a Dart SDK.
      sdkPath: "${Platform.environment["FLUTTER_ROOT"]}/bin/cache/dart-sdk",
    ).check(root, converted: converted);
  } finally {
    temporary.deleteSync(recursive: true);
  }
}

/// The text of each line of [code] that [findingsIn] finds a declaration at.
Future<List<String>> unusedIn(
  String code, {
  String use = "void main() {}",
  Map<String, String> files = const <String, String>{},
}) async {
  final found = await findingsIn(code, use: use, files: files);
  final lines = code.split("\n");
  return [
    for (final finding in found)
      if (finding.rule == "unused-declaration" &&
          finding.path == "$one/lib/src/code.dart")
        // The fixture adds an import above.
        lines[finding.line - 2].trim()
      else
        "$finding",
  ];
}
