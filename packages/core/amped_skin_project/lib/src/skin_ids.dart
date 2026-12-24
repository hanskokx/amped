import "package:amped_maki/amped_maki_core.dart";

import "skin_files.dart";

/// What an id names, which decides where it may be written again.
enum SkinIdKind { bitmap, font, color, object }

/// An id of a modern skin: an element's, a bitmap's, a font's or a color's.
class SkinId {
  const SkinId(this.name, this.kind);

  final String name;
  final SkinIdKind kind;
}

/// A place an id is written.
class SkinIdUse {
  const SkinIdUse(this.path, this.offset, this.length);

  final String path;
  final int offset;
  final int length;
}

const Set<String> _bitmapReferences = {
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
const Set<String> _objectReferences = {
  "action_target",
  "content",
  "inherit_group",
  "target",
};

final RegExp _element = RegExp(
  r"""<!--[\s\S]*?(?:-->|$)|<([A-Za-z_][\w:.\-]*)((?:[^<>"']|"[^"]*"|'[^']*')*)>""",
);
final RegExp _attribute = RegExp(
  r"""([A-Za-z_][\w:.\-]*)\s*=\s*(?:"([^"]*)"|'([^']*)')""",
);

SkinIdKind _declared(String tag) => switch (tag) {
  "bitmap" => SkinIdKind.bitmap,
  "truetypefont" || "bitmapfont" => SkinIdKind.font,
  "color" => SkinIdKind.color,
  _ => SkinIdKind.object,
};

// Each quoted value of [source] that is an id: where it is written, what it
// says and what kind it names; [declares] where the element gives itself that
// id. A `<group id>` names a group made elsewhere, so it declares nothing.
Iterable<
  ({int offset, String name, String tag, SkinIdKind kind, bool declares})
>
_values(String source) sync* {
  for (final element in _element.allMatches(source)) {
    final tag = element[1]?.toLowerCase();
    if (tag == null) continue;
    final from = element.start + 1 + element[1]!.length;
    for (final attribute in _attribute.allMatches(element[2]!)) {
      final key = attribute[1]!.toLowerCase();
      final name = (attribute[2] ?? attribute[3])!;
      final kind = key == "id"
          ? _declared(tag)
          : _bitmapReferences.contains(key)
          ? SkinIdKind.bitmap
          : key == "font"
          ? SkinIdKind.font
          : key == "color"
          ? SkinIdKind.color
          : _objectReferences.contains(key)
          ? SkinIdKind.object
          : null;
      if (kind == null || name.isEmpty) continue;
      yield (
        offset: from + attribute.end - 1 - name.length,
        name: name,
        tag: tag,
        kind: kind,
        declares: key == "id" && tag != "group",
      );
    }
  }
}

bool _isXml(String path) => path.toLowerCase().endsWith(".xml");
bool _isScript(String path) =>
    path.toLowerCase().endsWith(".m") || path.toLowerCase().endsWith(".mi");

// The text inside the quotes of each string of a script.
Iterable<(int, String)> _strings(String source) sync* {
  for (final token in tokenizeMaki(source)) {
    if (token.kind != MakiTokenKind.string) continue;
    final text = token.text(source);
    if (text.length < 3) continue;
    yield (token.start + 1, text.substring(1, text.length - 1));
  }
}

/// The id written at [offset] of the file [path], in an attribute of an XML
/// file or a string of a script; null where there is none that an element of
/// the skin declares.
SkinId? skinIdAt(SkinFiles files, String path, int offset) {
  final declared = <(String, SkinIdKind)>{
    for (final file in files.paths.where(_isXml))
      for (final value in _values(files.readText(file) ?? ""))
        if (value.declares) (value.name.toLowerCase(), value.kind),
  };
  bool within(int start, String name) =>
      offset >= start && offset <= start + name.length;
  final source = files.readText(path) ?? "";
  if (_isXml(path)) {
    for (final value in _values(source)) {
      if (within(value.offset, value.name) &&
          declared.contains((value.name.toLowerCase(), value.kind))) {
        return SkinId(value.name, value.kind);
      }
    }
  } else if (_isScript(path)) {
    for (final (start, name) in _strings(source)) {
      if (!within(start, name)) continue;
      for (final kind in [SkinIdKind.object, SkinIdKind.bitmap]) {
        if (declared.contains((name.toLowerCase(), kind))) {
          return SkinId(name, kind);
        }
      }
    }
  }
  return null;
}

/// Every place [id] is written: in the skin's XML, and, for an object's, in the
/// strings of its scripts. Ids are matched whatever their case, as the player
/// matches them.
List<SkinIdUse> skinIdUses(SkinFiles files, SkinId id) {
  final name = id.name.toLowerCase();
  return [
    for (final path in files.paths)
      if (_isXml(path)) ...[
        for (final value in _values(files.readText(path) ?? ""))
          if (value.kind == id.kind && value.name.toLowerCase() == name)
            SkinIdUse(path, value.offset, value.name.length),
      ] else if (id.kind == SkinIdKind.object && _isScript(path)) ...[
        for (final (start, text) in _strings(files.readText(path) ?? ""))
          if (text.toLowerCase() == name) SkinIdUse(path, start, text.length),
      ],
  ];
}

/// What the XML of a skin points to from one of its attributes.
class SkinXmlLink {
  const SkinXmlLink(this.start, this.length, this.path, [this.offset]);

  /// Where the link is written: the attribute's value.
  final int start;
  final int length;

  /// The file it leads to.
  final String path;

  /// Where an id is declared in [path]; null for a link to a whole file.
  final int? offset;
}

/// What the attribute value at [offset] of the XML file [path] leads to: the
/// file a `file` names, looked for beside the XML and then from the root, or
/// the declaration of an id. Null where there is nowhere to go.
SkinXmlLink? skinXmlLinkAt(SkinFiles files, String path, int offset) {
  final source = files.readText(path) ?? "";
  for (final element in _element.allMatches(source)) {
    final tag = element[1]?.toLowerCase();
    if (tag == null || offset < element.start || offset >= element.end) {
      continue;
    }
    final from = element.start + 1 + element[1]!.length;
    for (final attribute in _attribute.allMatches(element[2]!)) {
      final value = (attribute[2] ?? attribute[3])!;
      final start = from + attribute.end - 1 - value.length;
      if (offset < start || offset > start + value.length) continue;
      final key = attribute[1]!.toLowerCase();
      if (key == "file" || key == "filename") {
        final folder = path.substring(0, path.lastIndexOf("/") + 1);
        final file =
            files.resolve("$folder${value.trim()}") ??
            files.resolve(value.trim());
        return file == null ? null : SkinXmlLink(start, value.length, file);
      }
      if (key == "id" && tag != "group") return null;
      final kind = key == "id"
          ? SkinIdKind.object
          : _bitmapReferences.contains(key)
          ? SkinIdKind.bitmap
          : key == "font"
          ? SkinIdKind.font
          : key == "color"
          ? SkinIdKind.color
          : key == "cursor" || _objectReferences.contains(key)
          ? SkinIdKind.object
          : null;
      // A group and a cursor are each made by one kind of element.
      final maker = switch (key) {
        "id" => "groupdef",
        "cursor" => "cursor",
        _ => null,
      };
      if (kind == null) return null;
      for (final file in files.paths.where(_isXml)) {
        for (final found in _values(files.readText(file) ?? "")) {
          if (found.declares &&
              found.kind == kind &&
              (maker == null || found.tag == maker) &&
              found.name.toLowerCase() == value.toLowerCase()) {
            return SkinXmlLink(start, value.length, file, found.offset);
          }
        }
      }
      return null;
    }
  }
  return null;
}

/// What a link leads to, to be shown before it is followed.
typedef SkinXmlDoc = ({String code, String? comment});

/// The declaring tag of an id's [link] with the comment right above it, or,
/// for a link to a file, the comment the file opens with.
SkinXmlDoc skinXmlDoc(SkinFiles files, SkinXmlLink link) {
  final source = files.readText(link.path) ?? "";
  final offset = link.offset;
  if (offset == null) {
    final opening = _isScript(link.path)
        ? RegExp(r"^\s*((?://[^\n]*\n\s*?)+|/\*[\s\S]*?\*/)")
        : RegExp(r"^\s*(?:<\?[^>]*\?>\s*)?<!--([\s\S]*?)-->");
    final found = _isXml(link.path) || _isScript(link.path)
        ? opening.firstMatch(source)?.group(1)
        : null;
    return (code: "", comment: _words(found));
  }
  String? above;
  var end = 0;
  for (final element in _element.allMatches(source)) {
    if (element[1] == null) {
      above = element[0];
      end = element.end;
    } else if (offset < element.end) {
      // A blank line, or another tag, parts a comment from this one.
      final between = source.substring(end, element.start);
      final mine =
          between.trim().isEmpty && "\n".allMatches(between).length < 2;
      return (
        code: element[0]!.replaceAll(RegExp(r"\s+"), " "),
        comment: mine
            ? _words(above?.replaceAll(RegExp("^<!--|-->\$"), ""))
            : null,
      );
    } else {
      above = null;
    }
  }
  return (code: "", comment: null);
}

String? _words(String? comment) {
  final text = plainComment(comment ?? "");
  return text.isEmpty ? null : text;
}
