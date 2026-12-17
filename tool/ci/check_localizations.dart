// Fails when a localization key goes unused, or when a user-facing string is
// hardcoded instead of coming from a catalog.
//
// Run from the repository root, after `flutter pub get` (it resolves the
// workspace with the analyzer package, so it needs the package config):
//
//     dart run tool/ci/check_localizations.dart
//
// Two checks:
//
// 1. Every key of every template ARB file is read somewhere in production
//    code. A read counts only when the receiver's static type is that
//    catalog's localizations class, so a `close` on some unrelated object
//    does not keep a catalog's `close` key alive.
//
// 2. No user-facing string is a literal. `Text("...")` and the `tooltip:`,
//    `semanticsLabel:` and `hintText:` arguments take their text from a
//    catalog. A literal counts when it holds a letter, once its `${...}` holes
//    are left out, so the punctuation and symbols around interpolated values
//    ("% ", ". ", a glyph) are not findings. Strings that are language-neutral
//    - the app name, a URL - are listed in [allowedStrings] with a reason, and
//    packages that have no catalog yet in [unlocalizedPackages]. Both lists
//    only ever shrink: a stale entry is an error.
//
// Reads and literals are found by resolving every file under the app's `lib/`
// and each package's `lib/` and walking its AST. Generated output
// (`*.g.dart`, `*.mapper.dart`, `*.freezed.dart`, `lib/src/generated/`,
// `lib/l10n/`) is skipped: it is produced from the catalogs, not written by
// hand, so it neither keeps keys alive nor counts as hardcoded.
import "dart:convert";
import "dart:io";

import "package:analyzer/dart/analysis/analysis_context_collection.dart";
import "package:analyzer/dart/analysis/results.dart";
import "package:analyzer/dart/ast/ast.dart";
import "package:analyzer/dart/ast/visitor.dart";
import "package:analyzer/source/line_info.dart";

/// Language-neutral strings that need no catalog entry, as content -> reason.
///
/// These are the only literals allowed in `Text` and the gated named
/// arguments. An entry that matches no finding is stale and fails the check,
/// so the list only shrinks.
const Map<String, String> allowedStrings = <String, String>{
  "Amped": "The app name, the same in every language.",
  "www.amped-player.com": "The website address, not a word to translate.",
  "https://": "A URL scheme shown as an input hint.",
};

/// Packages that have no localization catalog yet, as `packages/<layer>/<name>`
/// paths. Their hardcoded strings are reported nowhere until they grow one.
///
/// The entry of a package that has an `l10n.yaml` - or that no longer exists -
/// is stale and fails the check, so localizing a package removes it from this
/// list, and the list only shrinks.
const Set<String> unlocalizedPackages = <String>{
  // Renders the classic Winamp skin; its one Flutter-side string is the
  // `<browser>` pane fallback. It has no catalog of its own.
  "packages/core/amped_wasabi",
  // The web-based visual studio; none of its UI is localized yet.
  "packages/feature/amped_vis_studio",
};

/// The arguments whose string literals must come from a catalog.
const Set<String> gatedArgumentNames = <String>{
  "tooltip",
  "semanticsLabel",
  "hintText",
};

/// A hardcoded user-facing string.
class Finding {
  const Finding(this.path, this.line, this.surface, this.content);

  final String path;
  final int line;

  /// The surface it sits on: `Text`, `tooltip`, `semanticsLabel` or `hintText`.
  final String surface;
  final String content;

  @override
  String toString() => '$path:$line: $surface: "$content"';
}

/// One localization catalog: the keys of a template ARB and the class that
/// serves them.
class Catalog {
  const Catalog({
    required this.className,
    required this.arbPath,
    required this.keys,
  });

  final String className;
  final String arbPath;
  final Set<String> keys;
}

/// The message keys of an ARB [json] string: the top-level entries that are not
/// metadata (`@...` or `@@...`).
Set<String> arbKeys(String json) {
  final decoded = jsonDecode(json);
  if (decoded is! Map<String, dynamic>) return const <String>{};
  return decoded.keys.where((key) => !key.startsWith("@")).toSet();
}

/// The flat `key: value` pairs of an `l10n.yaml`, comments and blank lines
/// dropped and surrounding quotes stripped.
Map<String, String> parseL10nYaml(String yaml) {
  final map = <String, String>{};
  for (final line in yaml.split("\n")) {
    final trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith("#")) continue;
    final colon = trimmed.indexOf(":");
    if (colon < 0) continue;
    var value = trimmed.substring(colon + 1).trim();
    if (value.length >= 2 &&
        (value.startsWith('"') && value.endsWith('"') ||
            value.startsWith("'") && value.endsWith("'"))) {
      value = value.substring(1, value.length - 1);
    }
    map[trimmed.substring(0, colon).trim()] = value;
  }
  return map;
}

/// The class name gen-l10n derives from an output file name when the
/// `l10n.yaml` does not name one: `app_localizations.dart` -> `AppLocalizations`.
String classNameFromOutputFile(String file) {
  final base = file.replaceAll(RegExp(r"\.dart$"), "");
  return base
      .split("_")
      .map(
        (part) => part.isEmpty
            ? part
            : "${part[0].toUpperCase()}${part.substring(1)}",
      )
      .join();
}

/// The literal text inside [literal]: the contents of a plain string, or of the
/// literal parts of an interpolation, with every `${...}` expression left out.
String literalContent(StringLiteral literal) {
  final buffer = StringBuffer();
  void walk(StringLiteral node) {
    if (node is SimpleStringLiteral) {
      buffer.write(node.value);
    } else if (node is StringInterpolation) {
      for (final element in node.elements) {
        if (element is InterpolationString) buffer.write(element.value);
      }
    } else if (node is AdjacentStrings) {
      for (final part in node.strings) {
        walk(part);
      }
    }
  }

  walk(literal);
  return buffer.toString();
}

/// Whether [literal] holds text to translate: a letter, once its `${...}`
/// holes are left out. `Text("${_rgb[i]}")` and `Text("$percent%")` hold
/// none; `Text("Version ${info.version}")` holds "Version".
final RegExp _letter = RegExp(r"\p{L}", unicode: true);

bool hasTranslatableText(StringLiteral literal) =>
    _letter.hasMatch(literalContent(literal));

/// The (class, key) pairs of [catalog] that no read in [reads] covers. [reads]
/// holds the (receiver class, member) pairs seen while walking the sources; a
/// key is used when a read names it on a receiver of that catalog's class.
Set<(String, String)> unusedKeys(
  Map<String, Set<String>> catalog,
  Set<(String, String)> reads,
) {
  final unused = <(String, String)>{};
  for (final entry in catalog.entries) {
    for (final key in entry.value) {
      if (!reads.contains((entry.key, key))) unused.add((entry.key, key));
    }
  }
  return unused;
}

/// Collects the (receiver class, member) pairs a unit reads, by the static type
/// of the receiver. Covers `localizations.key` (a prefixed identifier or a
/// property access) and `localizations.method(...)` (a method invocation).
class _ReadVisitor extends RecursiveAstVisitor<void> {
  _ReadVisitor(this.reads);

  final Set<(String, String)> reads;

  void _record(Expression? target, String name) {
    final className = target?.staticType?.element?.name;
    if (className != null) reads.add((className, name));
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    _record(node.target, node.methodName.name);
    super.visitMethodInvocation(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    _record(node.target, node.propertyName.name);
    super.visitPropertyAccess(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    _record(node.prefix, node.identifier.name);
    super.visitPrefixedIdentifier(node);
  }
}

/// Collects the hardcoded [Finding]s in a unit: string literals on `Text` and
/// on the [gatedArgumentNames].
class _StringVisitor extends RecursiveAstVisitor<void> {
  _StringVisitor(this.findings, this.path, this.lineInfo);

  final List<Finding> findings;
  final String path;
  final LineInfo lineInfo;

  void _record(Expression expression, String surface) {
    if (expression is StringLiteral && hasTranslatableText(expression)) {
      findings.add(
        Finding(
          path,
          lineInfo.getLocation(expression.offset).lineNumber,
          surface,
          literalContent(expression),
        ),
      );
    }
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (node.constructorName.type.name.lexeme == "Text") {
      for (final argument in node.argumentList.arguments) {
        if (argument is NamedArgument) continue;
        _record(argument.argumentExpression, "Text");
        break;
      }
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitNamedArgument(NamedArgument node) {
    if (gatedArgumentNames.contains(node.name.lexeme)) {
      _record(node.argumentExpression, node.name.lexeme);
    }
    super.visitNamedArgument(node);
  }
}

/// The `packages/<layer>/<name>` directories under [root].
List<Directory> packageDirs(Directory root) {
  final packages = Directory("${root.path}/packages");
  if (!packages.existsSync()) return const <Directory>[];
  return <Directory>[
    for (final layer in packages.listSync().whereType<Directory>())
      for (final pkg in layer.listSync().whereType<Directory>()) pkg,
  ]..sort((a, b) => a.path.compareTo(b.path));
}

/// The directories to hand the analyzer: the root and every package, because
/// the root's `analysis_options.yaml` excludes `packages/**`.
List<String> includedPaths(Directory root) => <String>[
  root.path,
  for (final dir in packageDirs(root)) dir.path,
];

/// The catalog each `l10n.yaml` under [root] describes, deduplicated by the
/// template ARB it reads (the app's root and package `l10n.yaml` name the same
/// catalog).
List<Catalog> discoverCatalogs(Directory root) {
  final yamls = <File>[
    if (File("${root.path}/l10n.yaml").existsSync())
      File("${root.path}/l10n.yaml"),
    for (final dir in packageDirs(root))
      if (File("${dir.path}/l10n.yaml").existsSync())
        File("${dir.path}/l10n.yaml"),
  ];
  final byArb = <String, Catalog>{};
  for (final yaml in yamls) {
    final config = parseL10nYaml(yaml.readAsStringSync());
    final arbDir = config["arb-dir"];
    final template = config["template-arb-file"];
    if (arbDir == null || template == null) continue;
    final arbPath = yaml.parent.uri.resolve("$arbDir/$template").toFilePath();
    if (byArb.containsKey(arbPath)) continue;
    final arbFile = File(arbPath);
    if (!arbFile.existsSync()) continue;
    final className =
        config["output-class"] ??
        classNameFromOutputFile(config["output-localization-file"] ?? "");
    byArb[arbPath] = Catalog(
      className: className,
      arbPath: arbPath,
      keys: arbKeys(arbFile.readAsStringSync()),
    );
  }
  return byArb.values.toList()
    ..sort((a, b) => a.className.compareTo(b.className));
}

/// The production Dart files to scan: the app's and each package's `lib/`,
/// minus generated output.
List<File> productionFiles(Directory root) {
  final libs = <Directory>[
    Directory("${root.path}/lib"),
    for (final dir in packageDirs(root)) Directory("${dir.path}/lib"),
  ];
  return <File>[
    for (final lib in libs)
      if (lib.existsSync())
        for (final entity in lib.listSync(recursive: true))
          if (entity is File &&
              entity.path.endsWith(".dart") &&
              _isProduction(entity.path))
            entity,
  ]..sort((a, b) => a.path.compareTo(b.path));
}

bool _isProduction(String path) {
  if (path.endsWith(".g.dart") ||
      path.endsWith(".mapper.dart") ||
      path.endsWith(".freezed.dart")) {
    return false;
  }
  return !path.contains("/generated/") && !path.contains("/l10n/");
}

/// [path] relative to [root], for readable findings.
String _relative(String path, Directory root) {
  final prefix = "${root.path}${Platform.pathSeparator}";
  return path.startsWith(prefix) ? path.substring(prefix.length) : path;
}

Future<void> main(List<String> args) async {
  final root = Directory.current;
  final catalogs = discoverCatalogs(root);
  final files = productionFiles(root);

  final reads = <(String, String)>{};
  final findings = <Finding>[];
  final collection = AnalysisContextCollection(
    includedPaths: includedPaths(root),
  );
  try {
    for (final file in files) {
      final result = await collection
          .contextFor(file.path)
          .currentSession
          .getResolvedUnit(file.path);
      if (result is! ResolvedUnitResult) continue;
      result.unit.accept(_ReadVisitor(reads));
      result.unit.accept(
        _StringVisitor(findings, _relative(file.path, root), result.lineInfo),
      );
    }
  } finally {
    await collection.dispose();
  }

  final errors = <String>[];

  final catalog = <String, Set<String>>{
    for (final catalog in catalogs) catalog.className: catalog.keys,
  };
  final unused = unusedKeys(catalog, reads);
  if (unused.isNotEmpty) {
    final byClass = <String, List<String>>{};
    for (final (className, key) in unused) {
      byClass.putIfAbsent(className, () => <String>[]).add(key);
    }
    for (final entry
        in byClass.entries.toList()..sort((a, b) => a.key.compareTo(b.key))) {
      for (final key in entry.value.toList()..sort()) {
        errors.add("unused key ${entry.key}.$key");
      }
    }
  }

  for (final pkg in unlocalizedPackages.toList()..sort()) {
    final dir = Directory("${root.path}/$pkg");
    if (!dir.existsSync()) {
      errors.add("unlocalizedPackages entry $pkg does not exist");
    } else if (File("${dir.path}/l10n.yaml").existsSync()) {
      errors.add(
        "unlocalizedPackages entry $pkg has an l10n.yaml now; remove it "
        "(the list only shrinks).",
      );
    }
  }

  final seenAllowed = <String>{};
  var exempt = 0;
  for (final finding in findings) {
    if (unlocalizedPackages.any((pkg) => finding.path.startsWith("$pkg/"))) {
      exempt++;
      continue;
    }
    final reason = allowedStrings[finding.content];
    if (reason == null) {
      errors.add("hardcoded string in ${finding.path}:${finding.line}");
    } else {
      seenAllowed.add(finding.content);
    }
  }
  for (final stale in allowedStrings.keys.toSet().difference(seenAllowed)) {
    errors.add(
      'allowedStrings entry "$stale" matches no finding; remove it '
      "(the list only shrinks).",
    );
  }

  if (errors.isNotEmpty) {
    stderr.writeln("${errors.length} localization problems:");
    for (final error in errors) {
      stderr.writeln("  - $error");
    }
    stderr
      ..writeln()
      ..writeln(
        "Read a string from its catalog (AppLocalizations.of(context).key), or "
        "add the key to the template ARB and regenerate. A string that needs "
        "no translation belongs in allowedStrings in this file, with a reason.",
      );
    exit(1);
  }

  stdout.writeln(
    "Every localization key is used and no user-facing string is hardcoded "
    "(${catalogs.length} catalogs, ${files.length} files, "
    "${allowedStrings.length} allowed strings, $exempt exempt in "
    "unlocalized packages).",
  );
}
