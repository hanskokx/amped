import "skin_files.dart";
import "skin_xml_elements.g.dart";

/// What completes at a place of a modern skin's XML.
enum SkinXmlCompletionKind { element, attribute, value, closingTag }

/// One suggestion for a place of a skin's XML.
class SkinXmlCompletion {
  const SkinXmlCompletion(
    this.label,
    this.kind, {
    String? insertText,
    this.caretBack = 0,
  }) : insertText = insertText ?? label;

  final String label;
  final SkinXmlCompletionKind kind;

  /// What replaces the typed prefix.
  final String insertText;

  /// How far before the end of [insertText] the caret goes: 1 for between the
  /// quotes of a new attribute.
  final int caretBack;

  @override
  String toString() => "$kind $label";
}

/// Suggestions and the start of the word they replace.
class SkinXmlSuggestions {
  const SkinXmlSuggestions(this.start, this.completions);

  const SkinXmlSuggestions.none() : start = 0, completions = const [];

  final int start;
  final List<SkinXmlCompletion> completions;
}

/// A `file` attribute that names no file of the skin.
class SkinXmlMissingFile {
  const SkinXmlMissingFile({
    required this.tag,
    required this.file,
    required this.offset,
    required this.line,
    required this.column,
  });

  /// The element's name, lower-cased.
  final String tag;

  /// What the attribute says.
  final String file;

  /// Where [file] is written: its offset, and its line and column from 1.
  final int offset;
  final int line;
  final int column;
}

/// The attributes an element usually has, offered before the others.
const Map<String, List<String>> _usual = {
  "bitmap": ["id", "file", "x", "y", "w", "h", "gammagroup"],
  "button": [
    "id",
    "x",
    "y",
    "w",
    "h",
    "image",
    "downimage",
    "hoverimage",
    "action",
    "param",
    "tooltip",
  ],
  "togglebutton": [
    "id",
    "x",
    "y",
    "w",
    "h",
    "image",
    "downimage",
    "activeimage",
    "action",
    "cfgattrib",
    "tooltip",
  ],
  "layer": ["id", "image", "x", "y", "w", "h", "ghost", "alpha", "move"],
  "animatedlayer": [
    "id",
    "image",
    "x",
    "y",
    "w",
    "h",
    "framewidth",
    "frameheight",
    "speed",
    "autoplay",
  ],
  "slider": [
    "id",
    "x",
    "y",
    "w",
    "h",
    "action",
    "param",
    "thumb",
    "downthumb",
    "hoverthumb",
    "orientation",
    "low",
    "high",
  ],
  "text": [
    "id",
    "x",
    "y",
    "w",
    "h",
    "display",
    "default",
    "font",
    "fontsize",
    "color",
    "align",
    "ticker",
  ],
  "group": ["id", "x", "y", "w", "h", "relatx", "relaty", "relatw", "relath"],
  "groupdef": ["id", "w", "h", "background", "xuitag"],
  "container": ["id", "name", "default_x", "default_y", "default_visible"],
  "layout": [
    "id",
    "w",
    "h",
    "background",
    "minimum_w",
    "minimum_h",
    "desktopalpha",
    "drawbackground",
  ],
  "script": ["id", "file", "param"],
  "include": ["file"],
  "cursor": ["id", "file"],
  "color": ["id", "value", "gammagroup"],
  "truetypefont": ["id", "file"],
  "bitmapfont": ["id", "file", "charwidth", "charheight"],
};

/// The attributes whose value is the id of a bitmap.
const Set<String> _bitmapAttributes = {
  "activeimage",
  "background",
  "downimage",
  "downthumb",
  "hoverimage",
  "hoverthumb",
  "image",
  "inactiveimage",
  "thumb",
};

final RegExp _comment = RegExp(r"<!--[\s\S]*?(?:-->|$)");

/// [text] with its comments blanked, keeping offsets and lines.
String _withoutComments(String text) => text.replaceAllMapped(
  _comment,
  (m) => m[0]!.replaceAll(RegExp(r"[^\n]"), " "),
);

final RegExp _fileAttribute = RegExp(
  r"""<([A-Za-z_][\w:.-]*)\b[^>]*?\b(?:file|filename)\s*=\s*(["'])([^"'<>]*)\2""",
  dotAll: true,
);

/// The `file` attributes of the XML [text], the file [path] of the skin, that
/// name no file. A file is looked for beside the XML, then from the root.
/// Addresses, variables and patterns are not files of the skin.
List<SkinXmlMissingFile> skinXmlMissingFiles(
  SkinFiles files,
  String path,
  String text,
) {
  final blanked = _withoutComments(text);
  final folder = path.contains("/")
      ? path.substring(0, path.lastIndexOf("/") + 1)
      : "";
  final found = <SkinXmlMissingFile>[];
  for (final match in _fileAttribute.allMatches(blanked)) {
    final target = match[3]!.trim();
    if (target.isEmpty ||
        target.contains("://") ||
        target.contains("@") ||
        target.contains(r"$") ||
        target.contains("%") ||
        target.contains("*")) {
      continue;
    }
    if (files.exists("$folder$target") || files.exists(target)) continue;
    final offset = match.end - 1 - match[3]!.length;
    final before = blanked.substring(0, offset);
    found.add(
      SkinXmlMissingFile(
        tag: match[1]!.toLowerCase(),
        file: target,
        offset: offset,
        line: "\n".allMatches(before).length + 1,
        column: offset - before.lastIndexOf("\n"),
      ),
    );
  }
  return found;
}

/// The ids the elements named [tag] of the skin's XML files declare.
List<String> _ids(SkinFiles files, Set<String> tags) {
  final pattern = RegExp(
    '<(?:${tags.join("|")})\\b[^>]*?\\sid\\s*=\\s*"([^"]*)"',
    caseSensitive: false,
  );
  return {
    for (final path in files.paths)
      if (path.toLowerCase().endsWith(".xml"))
        for (final m in pattern.allMatches(
          _withoutComments(files.readText(path) ?? ""),
        ))
          m[1]!,
  }.toList()..sort();
}

/// The files a `file` attribute of an element [tag] in [path] may name.
List<String> _filesFor(SkinFiles files, String path, String tag) {
  final suffixes = switch (tag) {
    "script" => const [".maki"],
    "include" => const [".xml"],
    "cursor" => const [".cur", ".ani"],
    "truetypefont" => const [".ttf", ".otf"],
    _ => const [".png", ".bmp", ".jpg", ".jpeg", ".gif"],
  };
  final folder = path.contains("/")
      ? path.substring(0, path.lastIndexOf("/") + 1)
      : "";
  return [
    for (final file in files.paths)
      if (suffixes.any(file.toLowerCase().endsWith))
        file.startsWith(folder) ? file.substring(folder.length) : file,
  ]..sort();
}

final RegExp _openTag = RegExp(r"<([A-Za-z_][\w:.-]*)");

/// What completes at [offset] of the XML [text], the file [path] of a modern
/// skin: element names after `<`, attribute names inside a tag, ids and file
/// names inside an attribute's quotes, and the open element after `</`.
SkinXmlSuggestions completeSkinXml(
  SkinFiles files,
  String path,
  String text,
  int offset,
) {
  final opened = text.substring(0, offset);
  // An open comment has nothing to complete.
  if (opened.lastIndexOf("<!--") > opened.lastIndexOf("-->")) {
    return const SkinXmlSuggestions.none();
  }
  final before = _withoutComments(opened);
  final bracket = before.lastIndexOf("<");
  if (bracket < 0 || before.indexOf(">", bracket) >= 0) {
    // Between elements, or in the text of one. A `>` inside quotes is not
    // told apart, which only means nothing is offered there.
    return const SkinXmlSuggestions.none();
  }
  final tag = before.substring(bracket);
  SkinXmlSuggestions among(
    String prefix,
    Iterable<SkinXmlCompletion> all,
  ) => SkinXmlSuggestions(offset - prefix.length, [
    for (final c in all)
      if (c.label.toLowerCase().startsWith(prefix.toLowerCase())) c,
  ]);

  if (tag.startsWith("</")) {
    final open = <String>[];
    for (final m in RegExp(
      r"<(/?)([A-Za-z_][\w:.-]*)[^<>]*?(/?)>",
    ).allMatches(before.substring(0, bracket))) {
      if (m[1] == "/") {
        if (open.isNotEmpty) open.removeLast();
      } else if (m[3] != "/") {
        open.add(m[2]!);
      }
    }
    if (open.isEmpty) return const SkinXmlSuggestions.none();
    return among(tag.substring(2), [
      SkinXmlCompletion(
        open.last,
        SkinXmlCompletionKind.closingTag,
        insertText: "${open.last}>",
      ),
    ]);
  }

  final name = _openTag.matchAsPrefix(tag)?[1];
  // Still writing the element's name.
  if (name == null || tag.length == name.length + 1) {
    return among(tag.substring(1), [
      for (final element in skinXmlElements)
        SkinXmlCompletion(element, SkinXmlCompletionKind.element),
    ]);
  }

  final element = name.toLowerCase();
  // Inside an attribute's quotes.
  final value = RegExp(
    r"""([\w:.#-]+)\s*=\s*(?:"([^"]*)|'([^']*))$""",
  ).firstMatch(tag);
  final quotes = RegExp(r"""[\w:.#-]+\s*=\s*(?:"[^"]*"|'[^']*')""");
  if (value != null && !tag.substring(0, value.start).endsWith("=")) {
    final attribute = value[1]!.toLowerCase();
    final prefix = value[2] ?? value[3] ?? "";
    final values = switch (attribute) {
      "file" => _filesFor(files, path, element),
      "cursor" => _ids(files, {"cursor"}),
      "id" when element == "group" => _ids(files, {"groupdef"}),
      "font" => _ids(files, {"truetypefont", "bitmapfont"}),
      _ when _bitmapAttributes.contains(attribute) => _ids(files, {"bitmap"}),
      _ => const <String>[],
    };
    return among(prefix, [
      for (final v in values) SkinXmlCompletion(v, SkinXmlCompletionKind.value),
    ]);
  }

  // An attribute's name: after a space.
  final word = RegExp(r"\s([\w:.#-]*)$").firstMatch(tag);
  if (word == null) return const SkinXmlSuggestions.none();
  final written = {
    for (final m in quotes.allMatches(tag))
      m[0]!.split("=").first.trim().toLowerCase(),
  };
  final usual = _usual[element] ?? const ["id", "x", "y", "w", "h"];
  return among(word[1]!, [
    for (final attribute in [
      ...usual,
      for (final a in skinXmlAttributes)
        if (!usual.contains(a)) a,
    ])
      if (!written.contains(attribute))
        SkinXmlCompletion(
          attribute,
          SkinXmlCompletionKind.attribute,
          insertText: '$attribute=""',
          caretBack: 1,
        ),
  ]);
}
