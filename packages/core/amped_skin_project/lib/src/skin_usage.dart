import "dart:convert";
import "dart:typed_data";

import "classic_cursors.dart";
import "skin_files.dart";
import "skin_fonts.dart";

const List<String> _imageSuffixes = [".png", ".bmp", ".jpg", ".jpeg", ".gif"];

// The pictures a classic player reads, by name without the suffix.
const Set<String> _classicPictures = {
  "main",
  "titlebar",
  "cbuttons",
  "shufrep",
  "volume",
  "balance",
  "monoster",
  "posbar",
  "playpaus",
  "numbers",
  "nums_ex",
  "text",
  "eqmain",
  "eqmain_iso",
  "eq_ex",
  "pledit",
  "mb",
  "avs",
  "video",
  "video_logo",
  "gen",
  "genex",
  "notfound",
};

// What travels with a skin for the person who gets it: its license and readme,
// and a font's.
final RegExp _notes = RegExp(
  r"^(read[ _-]?me|licen[cs]e|copying|ofl)([ _.\-]|$)"
  r"|[ _.\-](licen[cs]e|ofl)\.(txt|md)$",
);

const Set<String> _noteSuffixes = {"", "txt", "md", "nfo"};

/// Whether [path] is a license or readme, which an export always keeps and
/// the player shows beside the skin's preview.
bool isSkinNotes(String path) {
  final name = _name(path);
  final cut = name.lastIndexOf(".");
  return _noteSuffixes.contains(cut < 0 ? "" : name.substring(cut + 1)) &&
      _notes.hasMatch(name);
}

/// What an export of a skin leaves behind.
class SkinUsage {
  const SkinUsage(this.unused, this.rewritten);

  /// The files the skin does not use, in path order.
  final List<String> unused;

  /// The XML files that declared a font among [unused], without it.
  final Map<String, Uint8List> rewritten;
}

bool _isImage(String path) => _imageSuffixes.any(path.toLowerCase().endsWith);

bool _isFont(String path) => skinFontSuffixes.any(path.toLowerCase().endsWith);

String _name(String path) =>
    path.replaceAll("\\", "/").split("/").last.toLowerCase();

// The text files a classic player reads.
const Set<String> _classicTexts = {"pledit.txt", "viscolor.txt", "region.txt"};

/// The unused files of a classic skin: the player reads its pictures, cursors
/// and text files by name, in any folder, and nothing else.
SkinUsage classicSkinUsage(SkinFiles files) {
  final cursors = {
    for (final cursor in classicCursorFiles) ...[
      cursor,
      "${cursor.substring(0, cursor.length - 4)}.ani",
    ],
  };
  bool read(String name) =>
      _classicTexts.contains(name) ||
      cursors.contains(name) ||
      (_isImage(name) &&
          _classicPictures.contains(name.substring(0, name.lastIndexOf("."))));
  return SkinUsage([
    for (final path in files.paths)
      if (!read(_name(path)) && !isSkinNotes(path)) path,
  ], const {});
}

final RegExp _comment = RegExp(r"<!--.*?-->", dotAll: true);

final RegExp _fontElement = RegExp(
  r"""<truetypefont\b[^>]*?(?:/>|>\s*</truetypefont\s*>)""",
  caseSensitive: false,
);

String? _attribute(String element, String name) => RegExp(
  "\\b$name\\s*=\\s*[\"']([^\"']*)[\"']",
  caseSensitive: false,
).firstMatch(element)?[1];

// Whether [word] stands in [corpus], not as the tail of a longer name. A
// compiled script's strings run into what follows them, so only text is held
// to where the word ends.
bool _names(String corpus, String word, {bool whole = false}) => RegExp(
  "(?<![a-z0-9_\\-])${RegExp.escape(word)}"
  "${whole ? r"(?![a-z0-9_\-.])" : ""}",
).hasMatch(corpus);

// A `file` attribute with a wildcard, such as `widgets\\load\\*.xml`.
final RegExp _wildcard = RegExp(r"""file\s*=\s*["']([^"']*\*[^"']*)["']""");

List<RegExp> _wildcards(String text) => [
  for (final match in _wildcard.allMatches(text))
    RegExp(
      "(^|/)"
      "${match[1]!.replaceAll("\\", "/").replaceAll("@skinpath@", "").split("/").where((p) => p.isNotEmpty && p != "." && p != "..").map((p) => p.split("*").map(RegExp.escape).join("[^/]*")).join("/")}"
      r"$",
    ),
];

/// The unused files of a modern skin: what cannot be reached from `skin.xml`
/// by the files its XML and scripts name, one naming the next. A declared font
/// is used when something also asks for its id. Where names cannot be known (a
/// script putting them together, a plugin's own XML reading the skin),
/// everything that could be meant is used.
SkinUsage modernSkinUsage(SkinFiles files) {
  const nothing = SkinUsage([], {});
  final root = files.resolve("skin.xml");
  // With nothing to start from there is no telling.
  if (root == null) return nothing;
  final xml = StringBuffer();
  final scripts = StringBuffer();
  final declarations = <String>[];
  final used = <String>{};
  final wildcards = <RegExp>[];
  var text = "";
  var code = "";

  // Reads what [path] names into [text] or [code].
  void read(String path) {
    used.add(path);
    final lower = path.toLowerCase();
    if (lower.endsWith(".maki")) {
      scripts.writeln(
        utf8.decode(files.read(path)!, allowMalformed: true).toLowerCase(),
      );
      code = scripts.toString();
    } else if (!_isImage(path) && !_isFont(path)) {
      var content = (files.readText(path) ?? "").toLowerCase();
      if (lower.endsWith(".xml")) {
        content = content.replaceAll(_comment, " ").replaceAll("&amp;", "&");
        declarations.addAll([
          for (final m in _fontElement.allMatches(content)) m[0]!,
        ]);
        content = content.replaceAll(_fontElement, " ");
        wildcards.addAll(_wildcards(content));
      }
      xml.writeln(content);
      text = xml.toString();
    }
  }

  bool named(String word, {bool whole = false}) =>
      _names(text, word, whole: whole) || _names(code, word);

  // A suffix alone is the end of a name put together while running.
  bool built(String name) {
    final cut = name.lastIndexOf(".");
    if (cut < 0) return false;
    final suffix = name.substring(cut);
    return code.contains(
          "${String.fromCharCode(suffix.length)}\u0000$suffix",
        ) ||
        text.contains('"$suffix"');
  }

  read(root);
  for (var more = true; more;) {
    more = false;
    // A plugin's XML, not in the skin, reads files of the skin by name.
    if (RegExp(r"@winamppath@[/\\]?plugins").hasMatch(text)) return nothing;
    for (final path in files.paths) {
      // A script's source is never loaded, only what it was compiled to; and
      // what a readme mentions is not used for that.
      if (used.contains(path) ||
          _isFont(path) ||
          isSkinNotes(path) ||
          path.toLowerCase().endsWith(".m")) {
        continue;
      }
      final name = _name(path);
      final lower = path.toLowerCase();
      final shown =
          !path.contains("/") &&
          _isImage(path) &&
          (name.startsWith("screenshot.") || name.startsWith("preview."));
      if (shown ||
          named(name) ||
          built(name) ||
          wildcards.any((w) => w.hasMatch(lower))) {
        read(path);
        more = true;
      }
    }
  }

  final askedFor = <String>{};
  for (final element in declarations) {
    final id = _attribute(element, "id");
    final file = _attribute(element, "file");
    if (id == null || file == null) continue;
    if (id.startsWith("wasabi.") ||
        id.startsWith("studio.") ||
        id == "arial" ||
        id == "tahoma" ||
        named(id, whole: true)) {
      askedFor.add(_name(file));
    }
  }
  for (final path in files.paths.where(_isFont)) {
    final name = _name(path);
    if (askedFor.contains(name) || named(name) || built(name)) used.add(path);
  }

  final unused = [
    for (final path in files.paths)
      if (!used.contains(path) && !isSkinNotes(path)) path,
  ];

  final gone = {for (final path in unused.where(_isFont)) _name(path)};
  final rewritten = <String, Uint8List>{};
  for (final path in files.paths) {
    if (gone.isEmpty || !path.toLowerCase().endsWith(".xml")) continue;
    final bytes = files.read(path)!;
    var utf = true;
    try {
      utf8.decode(bytes);
    } on FormatException {
      utf = false;
    }
    final before = files.readText(path)!;
    final after = before.replaceAllMapped(_fontElement, (m) {
      final file = _attribute(m[0]!, "file");
      return file != null && gone.contains(_name(file)) ? "" : m[0]!;
    });
    if (after != before) {
      rewritten[path] = utf ? utf8.encode(after) : latin1.encode(after);
    }
  }
  return SkinUsage(unused, rewritten);
}
