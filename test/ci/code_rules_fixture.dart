import "dart:io";

import "package:analyzer/dart/analysis/analysis_context_collection.dart";
import "package:analyzer/dart/analysis/results.dart";
import "package:analyzer/file_system/overlay_file_system.dart";
import "package:analyzer/file_system/physical_file_system.dart";

import "../../tool/ci/check_code_rules.dart";

final String _path = "${Directory.current.path}/lib/code_rules_fixture.dart";

final _files = OverlayResourceProvider(PhysicalResourceProvider.INSTANCE);

/// Shared by the tests of a file, as reading the SDK and Flutter takes seconds each time.
final AnalysisContextCollection _collection = AnalysisContextCollection(
  includedPaths: [_path],
  resourceProvider: _files,
  // Under `flutter test` the running executable is not in a Dart SDK.
  sdkPath: "${Platform.environment["FLUTTER_ROOT"]}/bin/cache/dart-sdk",
);

int _stamp = 0;

/// What a fixture imports, one line each.
const String imports =
    'import "dart:developer" as developer;\n'
    'import "package:arcane_framework/arcane_framework.dart";\n'
    'import "package:flutter/foundation.dart";\n'
    'import "package:flutter/widgets.dart";\n';

/// The findings in [content], resolved as a file of the application that does
/// not exist on disk.
Future<List<Finding>> findingsIn(String content) async {
  _files.setOverlay(_path, content: content, modificationStamp: _stamp++);
  final context = _collection.contextFor(_path);
  context.changeFile(_path);
  await context.applyPendingFileChanges();
  final result = await context.currentSession.getResolvedUnit(_path);
  return check("lib/fixture.dart", result as ResolvedUnitResult);
}

/// The rules [body] breaks, in order.
Future<List<String>> rulesIn(String body) async => [
  for (final finding in await findingsIn("$imports$body")) finding.rule,
];

/// The rules that [members], of a documented private class, break.
Future<List<String>> rulesInClass(String members) =>
    rulesIn("/// A fixture.\nclass _Fixture {\n$members\n}");

/// The rules that [members], of a documented public class, break.
Future<List<String>> rulesInPublicClass(String members) =>
    rulesIn("/// A fixture.\nclass Fixture {\n$members\n}");

/// Lets go of what the analyzer holds, once a file's tests are done.
Future<void> disposeFixtures() => _collection.dispose();
