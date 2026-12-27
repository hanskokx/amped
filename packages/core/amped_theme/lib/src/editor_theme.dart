import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";

import "palette.dart";

/// The colors of the studios' code editor. It colors the code area only.
class EditorTheme {
  const EditorTheme({
    required this.id,
    required this.name,
    required this.brightness,
    required this.background,
    required this.text,
    required this.lineNumber,
    required this.selection,
    required this.syntax,
    this.bold = const {},
    this.italic = const {},
    this.credit,
    this.link,
  });

  /// The id of Amped's own theme, one for each brightness: the app's palette
  /// as it is, tint and all.
  static const String amped = "amped";

  final String id;
  final String name;
  final Brightness brightness;
  final Color background;
  final Color text;
  final Color lineNumber;
  final Color selection;

  /// By kind of code; a kind left out keeps Amped's color.
  final Map<String, Color> syntax;
  final Set<String> bold;
  final Set<String> italic;

  /// Who made it, and where it comes from.
  final String? credit;
  final String? link;

  /// [base] with the code area's colors this theme's.
  AmpedPalette apply(AmpedPalette base) {
    Color faint(double amount) => Color.lerp(background, text, amount)!;
    return base.copyWith(
      background: background,
      code: background,
      cardOverPageSolid: faint(0.05),
      card: faint(0.05).withValues(alpha: 0.5),
      text: text,
      muted: faint(0.65),
      line: faint(0.14),
      track: faint(0.18),
      lineNumber: lineNumber,
      selection: selection,
      syntax: {...base.syntax, ...syntax},
      bold: bold,
      italic: italic,
    );
  }

  /// Puts the notices of the themes that are licensed among the app's.
  static void addLicenses() => LicenseRegistry.addLicense(() async* {
    yield const LicenseEntryWithLineBreaks(
      ["Solarized"],
      "Copyright (c) 2011 Ethan Schoonover\n\n$_mit",
    );
    yield const LicenseEntryWithLineBreaks(
      ["Darcula"],
      "Colors of the Darcula theme of IntelliJ IDEA Community Edition.\n"
      "Copyright 2000 JetBrains s.r.o.\n\n"
      "Licensed under the Apache License, Version 2.0: "
      "https://www.apache.org/licenses/LICENSE-2.0",
    );
  });

  static const String _mit =
      "Permission is hereby granted, free of charge, to any person obtaining "
      "a copy of this software and associated documentation files (the "
      '"Software"), to deal in the Software without restriction, including '
      "without limitation the rights to use, copy, modify, merge, publish, "
      "distribute, sublicense, and/or sell copies of the Software, and to "
      "permit persons to whom the Software is furnished to do so, subject to "
      "the following conditions:\n\nThe above copyright notice and this "
      "permission notice shall be included in all copies or substantial "
      'portions of the Software.\n\nTHE SOFTWARE IS PROVIDED "AS IS", '
      "WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT "
      "LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR "
      "PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR "
      "COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, "
      "WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT "
      "OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN "
      "THE SOFTWARE.";

  /// The themes that come with Amped, besides its own.
  static final List<EditorTheme> builtIn = [
    _kabukicho,
    _darcula,
    _solarizedDark,
    _solarizedLight,
  ];
}

// One color for each group of kinds, as most themes have them.
Map<String, Color> _colors({
  required Color comment,
  required Color docComment,
  required Color keyword,
  required Color control,
  required Color string,
  required Color number,
  required Color constant,
  required Color variable,
  required Color parameter,
  required Color property,
  required Color function,
  required Color builtin,
  required Color type,
  required Color tag,
  required Color attribute,
  required Color header,
  required Color punctuation,
  required Color operator,
}) => {
  "comment": comment,
  "docComment": docComment,
  "keyword": keyword,
  "control": control,
  "string": string,
  "number": number,
  "color": number,
  "constant": constant,
  "variable": variable,
  "value": variable,
  "parameter": parameter,
  "property": property,
  "function": function,
  "builtin": builtin,
  "type": type,
  "tag": tag,
  "attribute": attribute,
  "header": header,
  "punctuation": punctuation,
  "operator": operator,
};

const Color _pink = Color(0xFFF92AAD);
const Color _purple = Color(0xFFB141F1);
const Color _cyan = Color(0xFF58C7E0);
const Color _green = Color(0xFF54E484);
const Color _yellow = Color(0xFFE0B401);
const Color _paper = Color(0xFFD4CDDE);
const Color _dusk = Color(0xFF6071CC);

// After Victoria Drake's theme for VS Code.
final EditorTheme _kabukicho = EditorTheme(
  id: "kabukicho",
  name: "Kabukichō",
  brightness: Brightness.dark,
  background: const Color(0xFF1F1529),
  text: _paper,
  lineNumber: const Color(0xFF495495),
  selection: const Color(0x88463465),
  syntax: _colors(
    comment: _dusk,
    docComment: _dusk,
    keyword: _green,
    control: _pink,
    string: _purple,
    number: _purple,
    constant: _purple,
    variable: _cyan,
    parameter: _cyan,
    property: _cyan,
    function: _yellow,
    builtin: _cyan,
    type: _cyan,
    tag: _green,
    attribute: _purple,
    header: _pink,
    punctuation: _paper,
    operator: _pink,
  ),
  bold: const {"control", "operator", "parameter", "header"},
  italic: const {"comment", "docComment", "type", "property"},
  credit: "Victoria Drake",
  link: "https://github.com/victoriadrake/kabukicho-vscode",
);

final EditorTheme _darcula = EditorTheme(
  id: "darcula",
  name: "Darcula",
  brightness: Brightness.dark,
  background: const Color(0xFF2B2B2B),
  text: const Color(0xFFA9B7C6),
  lineNumber: const Color(0xFF606366),
  selection: const Color(0xFF214283),
  syntax: _colors(
    comment: const Color(0xFF808080),
    docComment: const Color(0xFF629755),
    keyword: const Color(0xFFCC7832),
    control: const Color(0xFFCC7832),
    string: const Color(0xFF6A8759),
    number: const Color(0xFF6897BB),
    constant: const Color(0xFF9876AA),
    variable: const Color(0xFFA9B7C6),
    parameter: const Color(0xFFA9B7C6),
    property: const Color(0xFF9876AA),
    function: const Color(0xFFFFC66D),
    builtin: const Color(0xFFA9B7C6),
    type: const Color(0xFFA9B7C6),
    tag: const Color(0xFFE8BF6A),
    attribute: const Color(0xFFBABABA),
    header: const Color(0xFFBBB529),
    punctuation: const Color(0xFFA9B7C6),
    operator: const Color(0xFFA9B7C6),
  ),
  italic: const {"docComment", "constant"},
  credit: "JetBrains",
  link: "https://github.com/JetBrains/intellij-community",
);

final EditorTheme _solarizedDark = EditorTheme(
  id: "solarized-dark",
  name: "Solarized Dark",
  brightness: Brightness.dark,
  background: const Color(0xFF002B36),
  text: const Color(0xFF93A1A1),
  lineNumber: const Color(0xFF586E75),
  selection: const Color(0xFF073642),
  syntax: _colors(
    comment: const Color(0xFF586E75),
    docComment: const Color(0xFF657B83),
    keyword: const Color(0xFF859900),
    control: const Color(0xFF859900),
    string: const Color(0xFF2AA198),
    number: const Color(0xFFD33682),
    constant: const Color(0xFF6C71C4),
    variable: const Color(0xFF93A1A1),
    parameter: const Color(0xFFCB4B16),
    property: const Color(0xFF268BD2),
    function: const Color(0xFF268BD2),
    builtin: const Color(0xFF268BD2),
    type: const Color(0xFFB58900),
    tag: const Color(0xFF268BD2),
    attribute: const Color(0xFF93A1A1),
    header: const Color(0xFFCB4B16),
    punctuation: const Color(0xFF839496),
    operator: const Color(0xFF859900),
  ),
  italic: const {"comment", "docComment"},
  credit: "Ethan Schoonover",
  link: "https://ethanschoonover.com/solarized/",
);

final EditorTheme _solarizedLight = EditorTheme(
  id: "solarized-light",
  name: "Solarized Light",
  brightness: Brightness.light,
  background: const Color(0xFFFDF6E3),
  text: const Color(0xFF586E75),
  lineNumber: const Color(0xFF93A1A1),
  selection: const Color(0xFFEEE8D5),
  syntax: _colors(
    comment: const Color(0xFF93A1A1),
    docComment: const Color(0xFF839496),
    keyword: const Color(0xFF859900),
    control: const Color(0xFF859900),
    string: const Color(0xFF2AA198),
    number: const Color(0xFFD33682),
    constant: const Color(0xFF6C71C4),
    variable: const Color(0xFF586E75),
    parameter: const Color(0xFFCB4B16),
    property: const Color(0xFF268BD2),
    function: const Color(0xFF268BD2),
    builtin: const Color(0xFF268BD2),
    type: const Color(0xFFB58900),
    tag: const Color(0xFF268BD2),
    attribute: const Color(0xFF586E75),
    header: const Color(0xFFCB4B16),
    punctuation: const Color(0xFF657B83),
    operator: const Color(0xFF859900),
  ),
  italic: const {"comment", "docComment"},
  credit: "Ethan Schoonover",
  link: "https://ethanschoonover.com/solarized/",
);
