import "dart:convert";
import "dart:io";

import "package:analyzer/dart/analysis/analysis_context_collection.dart";
import "package:analyzer/dart/analysis/results.dart";
import "package:analyzer/diagnostic/diagnostic.dart";
import "package:analyzer/file_system/overlay_file_system.dart";
import "package:analyzer/file_system/physical_file_system.dart";

import "../../tool/ci/check_code_rules.dart";

final String _path = "${Directory.current.path}/lib/code_rules_fixture.dart";

final _files = _withDeviceInfo(
  OverlayResourceProvider(PhysicalResourceProvider.INSTANCE),
);

/// Adds a stand-in for device_info_plus, which the application does not use, to
/// the packages that a fixture can import.
OverlayResourceProvider _withDeviceInfo(OverlayResourceProvider files) {
  final root = Directory.current.path;
  final configPath = "$root/.dart_tool/package_config.json";
  final config =
      jsonDecode(File(configPath).readAsStringSync()) as Map<String, dynamic>;
  (config["packages"] as List<dynamic>).add({
    "name": "device_info_plus",
    "rootUri": "file://$root/.dart_tool/device_info_plus",
    "packageUri": "lib/",
    "languageVersion": "3.0",
  });
  return files
    ..setOverlay(
      configPath,
      content: jsonEncode(config),
      modificationStamp: 0,
    )
    ..setOverlay(
      "$root/.dart_tool/device_info_plus/lib/device_info_plus.dart",
      content: "class DeviceInfoPlugin {}",
      modificationStamp: 0,
    );
}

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

/// What a fixture that looks things up or fails imports besides.
const String moreImports =
    'import "dart:async";\n'
    'import "dart:io";\n'
    'import "dart:math";\n'
    'import "package:amped_core/amped_core.dart";\n'
    'import "package:amped_platform_ui/amped_platform_ui.dart";\n'
    'import "package:amped_storage/amped_storage.dart";\n'
    'import "package:device_info_plus/device_info_plus.dart";\n'
    'import "package:package_info_plus/package_info_plus.dart";\n'
    'import "package:path_provider/path_provider.dart";\n'
    'import "package:shared_preferences/shared_preferences.dart";\n';

/// The findings in [content], resolved as a file of the application that does
/// not exist on disk, and checked as the file at [path].
///
/// With [compiles], an error in [content] is thrown: a call that does not
/// resolve would break no rule.
Future<List<Finding>> findingsIn(
  String content, {
  String path = "lib/fixture.dart",
  bool compiles = false,
}) async {
  _files.setOverlay(_path, content: content, modificationStamp: _stamp++);
  final context = _collection.contextFor(_path);
  context.changeFile(_path);
  await context.applyPendingFileChanges();
  final result = await context.currentSession.getResolvedUnit(_path);
  result as ResolvedUnitResult;
  if (compiles) {
    final errors = result.diagnostics.where(
      (diagnostic) => diagnostic.severity == Severity.error,
    );
    if (errors.isNotEmpty) throw StateError("The fixture is wrong: $errors");
  }
  return check(path, result);
}

/// The rules [body] breaks, in order.
Future<List<String>> rulesIn(String body) async => [
  for (final finding in await findingsIn("$imports$body")) finding.rule,
];

/// The rules that [members], of a documented private class, break.
Future<List<String>> rulesInClass(String members) =>
    rulesIn("/// A fixture.\nclass _Fixture {\n$members\n}");

/// [rulesInClass], for [members] that use what [moreImports] has, in the file
/// at [path]. [members] must compile.
Future<List<String>> rulesAt(
  String members, {
  String path = "lib/fixture.dart",
}) async => [
  for (final finding in await findingsIn(
    "$imports$moreImports/// A fixture.\nclass _Fixture {\n$members\n}",
    path: path,
    compiles: true,
  ))
    finding.rule,
];

/// The rules that [members], of a documented public class, break.
Future<List<String>> rulesInPublicClass(String members) =>
    rulesIn("/// A fixture.\nclass Fixture {\n$members\n}");

/// Lets go of what the analyzer holds, once a file's tests are done.
Future<void> disposeFixtures() => _collection.dispose();
