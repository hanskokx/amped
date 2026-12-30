import "package:analyzer/dart/analysis/results.dart";
import "package:analyzer/dart/ast/ast.dart";
import "package:analyzer/dart/element/element.dart";

/// Code whose imports, exports or parts are missing. It can't be judged: what
/// it uses would look unused, and what it calls would break no rule.
class UnresolvedCode implements Exception {
  const UnresolvedCode(this.places);

  /// Each missing file, as `path:line: uri`.
  final List<String> places;

  static const Set<String> _codes = {
    "uri_does_not_exist",
    "uri_has_not_been_generated",
  };

  static final RegExp _quotes = RegExp("[\"']");

  /// What [unit], at [path], names that is missing.
  static List<String> placesIn(String path, ResolvedUnitResult unit) {
    final offsets = <(int, int)>{
      for (final diagnostic in unit.diagnostics)
        if (_codes.contains(diagnostic.diagnosticCode.lowerCaseName))
          (diagnostic.offset, diagnostic.length),
      // The analyzer says nothing about the one for another platform.
      for (final directive in unit.unit.directives)
        if (directive is NamespaceDirective)
          for (final each in directive.configurations)
            if (!_exists(each.resolvedUri)) (each.uri.offset, each.uri.length),
    };
    return [
      for (final (offset, length) in offsets)
        _place(path, unit, offset, length),
    ];
  }

  static String _place(
    String path,
    ResolvedUnitResult unit,
    int offset,
    int length,
  ) {
    final line = unit.lineInfo.getLocation(offset).lineNumber;
    final uri = unit.content.substring(offset, offset + length);
    return "$path:$line: ${uri.replaceAll(_quotes, "")}";
  }

  static bool _exists(DirectiveUri? uri) =>
      uri is DirectiveUriWithSource && uri.source.exists();

  @override
  String toString() =>
      "${places.length} imports, exports or parts are missing:\n"
      "${places.map((place) => "  - $place\n").join()}"
      "Run `flutter pub get`, then "
      "`dart run build_runner build --workspace`, and check again.";
}
