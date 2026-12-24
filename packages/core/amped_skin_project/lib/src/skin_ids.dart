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
Iterable<({int offset, String name, SkinIdKind kind, bool declares})> _values(
  String source,
) sync* {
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
