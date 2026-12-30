import "dart:convert";
import "dart:io";

import "rule.dart";

/// `unused-dependency`: what a pubspec asks for and its package never imports.
class UnusedDependencies {
  const UnusedDependencies(this.root);

  final Directory root;

  static final RegExp _directive = RegExp(
    r"^\s*(?:import|export)\s[^;]*;",
    multiLine: true,
  );
  static final RegExp _package = RegExp(r"""["']package:(\w+)/""");

  /// Fonts and pictures of a package are read by this path.
  static final RegExp _asset = RegExp(r"packages/(\w+)/");
  static final RegExp _section = RegExp(r"^(\w+):");
  static final RegExp _entry = RegExp(r"^  (\w+):");

  static Iterable<String> _namesIn(RegExp pattern, String text) =>
      pattern.allMatches(text).map((match) => match.group(1)!);

  /// Where the packages are, by name, as `pub get` left it.
  Map<String, Uri> packages() {
    final file = File("${root.path}/.dart_tool/package_config.json");
    final config = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    return {
      for (final package
          in (config["packages"] as List<dynamic>).cast<Map<String, dynamic>>())
        package["name"] as String: file.uri.resolve(
          package["rootUri"] as String,
        ),
    };
  }

  /// Whether [name] is run or read by a tool, so that nothing imports it.
  static bool _isTool(String name, Uri? place) =>
      name == "build_runner" ||
      place != null &&
          File.fromUri(Uri.parse("$place/build.yaml")).existsSync();

  /// The dependencies in [pubspec], at [path], that none of the package's
  /// [code] refers to. A dev dependency may also be used by its [tests].
  List<Finding> check(
    String path,
    File pubspec, {
    required Iterable<File> code,
    required Iterable<File> tests,
  }) {
    Set<String> usedIn(Iterable<File> files) => {
      for (final text in files.map((file) => file.readAsStringSync())) ...[
        for (final directive in _directive.allMatches(text))
          ..._namesIn(_package, directive.group(0)!),
        ..._namesIn(_asset, text),
      ],
    };

    final lines = pubspec.readAsLinesSync();
    final options = File("${pubspec.parent.path}/analysis_options.yaml");
    final packages = this.packages();
    final inCode = usedIn(code);
    final inTests = {
      ...inCode,
      ...usedIn(tests),
      if (options.existsSync())
        ...RegExp(
              r"package:(\w+)/",
            )
            .allMatches(options.readAsStringSync())
            .map((match) => match.group(1)!),
    };
    // A package with assets or native code needs Flutter to build them.
    final needsFlutter = lines.any((line) => line.startsWith("flutter:"));

    final found = <Finding>[];
    var section = "";
    for (final (index, line) in lines.indexed) {
      section = _section.firstMatch(line)?.group(1) ?? section;
      final name = _entry.firstMatch(line)?.group(1);
      if (name == null) continue;
      final isUsed = switch (section) {
        "dependencies" =>
          inCode.contains(name) || name == "flutter" && needsFlutter,
        "dev_dependencies" =>
          inTests.contains(name) || _isTool(name, packages[name]),
        _ => true,
      };
      if (!isUsed && !_isAllowed(lines, index)) {
        found.add(Finding(path, index + 1, "unused-dependency"));
      }
    }
    return found;
  }

  /// Whether the comment above the line at [index] of a pubspec allows it.
  static bool _isAllowed(List<String> lines, int index) {
    for (var i = index - 1; i >= 0; i--) {
      final text = lines[i].trim();
      if (!text.startsWith("#")) return false;
      if (allowance.hasMatch(text.replaceFirst("#", "//"))) return true;
    }
    return false;
  }
}
