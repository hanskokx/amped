import "dart:convert";

import "package:material_ui/material_ui.dart";

import "editor_theme.dart";
import "palette.dart";

/// Why a file could not be read as a theme.
enum ThemeImportProblem {
  unreadable,
  noColors,

  /// It builds on another file, which is not here.
  include,
}

class ThemeImportException implements Exception {
  const ThemeImportException(this.problem);

  final ThemeImportProblem problem;

  @override
  String toString() => "ThemeImportException(${problem.name})";
}

// The TextMate scopes that stand for each kind, the closest first.
const Map<String, List<String>> _scopes = {
  "comment": ["comment.line.double-slash"],
  "docComment": ["comment.block.documentation"],
  "keyword": ["storage.type.function", "keyword.other"],
  "control": ["keyword.control"],
  "string": ["string.quoted.double"],
  "number": ["constant.numeric"],
  "color": ["constant.other.color"],
  "constant": ["constant.language"],
  "variable": ["variable.other.readwrite"],
  "value": ["string.unquoted"],
  "parameter": ["variable.parameter"],
  "property": ["variable.other.property"],
  "function": ["entity.name.function"],
  "builtin": ["support.function"],
  "type": ["entity.name.type", "support.type"],
  "tag": ["entity.name.tag"],
  "attribute": ["entity.other.attribute-name"],
  "header": ["meta.preprocessor", "entity.name.section"],
  "punctuation": ["punctuation.separator"],
  "operator": ["keyword.operator"],
};

/// Reads a VS Code color theme. What it leaves out stays Amped's.
EditorTheme parseEditorTheme(
  String source, {
  required String id,
  required String fallbackName,
}) {
  final Object? json;
  try {
    json = jsonDecode(_plainJson(source));
  } on FormatException {
    throw const ThemeImportException(ThemeImportProblem.unreadable);
  }
  if (json is! Map) {
    throw const ThemeImportException(ThemeImportProblem.unreadable);
  }
  if (json["include"] != null) {
    throw const ThemeImportException(ThemeImportProblem.include);
  }
  final colors = json["colors"] is Map ? json["colors"] as Map : const {};
  final rules = <(String, Map<Object?, Object?>)>[];
  // A rule without a scope is for all the text.
  var everywhere = const <Object?, Object?>{};
  for (final entry
      in json["tokenColors"] is List ? json["tokenColors"] as List : const []) {
    if (entry is! Map || entry["settings"] is! Map) continue;
    final settings = entry["settings"] as Map;
    final scope = entry["scope"];
    if (scope == null) {
      everywhere = settings;
      continue;
    }
    for (final part in scope is List ? scope : "$scope".split(",")) {
      final selector = "$part".trim();
      // One inside another scope is for some other language.
      if (!selector.contains(" ")) rules.add((selector, settings));
    }
  }
  if (colors["editor.background"] == null && rules.isEmpty) {
    throw const ThemeImportException(ThemeImportProblem.noColors);
  }

  final background = _color(
    colors["editor.background"] ?? everywhere["background"],
  );
  final dark = switch (json["type"]) {
    "light" => false,
    "dark" => true,
    _ => background == null || background.computeLuminance() < 0.5,
  };
  final base = dark ? AmpedPalette.site : AmpedPalette.light;
  final syntax = <String, Color>{};
  final bold = <String>{};
  final italic = <String>{};
  for (final MapEntry(key: kind, value: targets) in _scopes.entries) {
    for (final target in targets) {
      // The longest selector that covers the scope wins, then the later one.
      var length = 0;
      Map<Object?, Object?>? found;
      for (final (selector, settings) in rules) {
        if ((target == selector || target.startsWith("$selector.")) &&
            selector.length >= length) {
          length = selector.length;
          found = {...?found, ...settings};
        }
      }
      if (found == null) continue;
      if (_color(found["foreground"]) case final color?) syntax[kind] = color;
      final style = "${found["fontStyle"] ?? ""}";
      if (style.contains("bold")) bold.add(kind);
      if (style.contains("italic")) italic.add(kind);
      break;
    }
  }

  return EditorTheme(
    id: id,
    name: json["name"] is String ? json["name"] as String : fallbackName,
    brightness: dark ? Brightness.dark : Brightness.light,
    background: background ?? base.background,
    text:
        _color(colors["editor.foreground"] ?? everywhere["foreground"]) ??
        base.text,
    lineNumber:
        _color(colors["editorLineNumber.foreground"]) ?? base.lineNumber,
    selection: _color(colors["editor.selectionBackground"]) ?? base.selection,
    syntax: syntax,
    bold: bold,
    italic: italic,
  );
}

// `#RGB`, `#RRGGBB` or `#RRGGBBAA`.
Color? _color(Object? value) {
  if (value is! String || !value.startsWith("#")) return null;
  var hex = value.substring(1);
  if (hex.length == 3 || hex.length == 4) {
    hex = [for (final c in hex.split("")) "$c$c"].join();
  }
  if (hex.length == 6) hex = "${hex}FF";
  final number = int.tryParse(hex, radix: 16);
  if (hex.length != 8 || number == null) return null;
  return Color((number >> 8) | ((number & 0xFF) << 24));
}

final RegExp _commentOrString = RegExp(
  r'("(?:\\.|[^"\\])*")|//[^\n]*|/\*[\s\S]*?\*/',
);
final RegExp _trailingComma = RegExp(
  r'("(?:\\.|[^"\\])*")|,(?=\s*[}\]])',
);

// JSON as VS Code writes it, without its comments and trailing commas.
String _plainJson(String source) => source
    .replaceAllMapped(_commentOrString, (m) => m[1] ?? " ")
    .replaceAllMapped(_trailingComma, (m) => m[1] ?? "");
