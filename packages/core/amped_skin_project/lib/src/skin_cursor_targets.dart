import "skin_files.dart";

/// The elements of a modern skin that the pointer can be over, so that can
/// carry a `cursor`.
const Set<String> _targetTags = {
  "animatedlayer",
  "button",
  "group",
  "layer",
  "layout",
  "nstatesbutton",
  "rect",
  "slider",
  "songticker",
  "status",
  "text",
  "togglebutton",
  "vis",
};

// A comment, which is passed over, or a start tag with its attributes.
final RegExp _tag = RegExp(
  r"<!--[\s\S]*?-->|<([A-Za-z_][\w:.]*)((?:\s+[\w:.#-]+\s*=\s*"
  r"""(?:"[^"]*"|'[^']*'))*)\s*/?>""",
);

final RegExp _attribute = RegExp(
  r"""([\w:.#-]+)\s*=\s*(?:"([^"]*)"|'([^']*)')""",
);

Map<String, String> _attributes(String text) => {
  for (final m in _attribute.allMatches(text))
    m[1]!.toLowerCase(): m[2] ?? m[3]!,
};

/// An element a cursor can be given to: the [index]th start tag of the XML
/// file [file].
class SkinCursorTarget {
  const SkinCursorTarget(this.file, this.index, this.tag, this.id, this.cursor);

  final String file;
  final int index;
  final String tag;
  final String id;

  /// The id of the cursor it has, or null.
  final String? cursor;
}

/// The elements with an id in the XML files of a skin, in file order.
List<SkinCursorTarget> skinCursorTargets(SkinFiles files) {
  final found = <SkinCursorTarget>[];
  for (final file in files.paths) {
    if (!file.toLowerCase().endsWith(".xml")) continue;
    final matches = _tag.allMatches(files.readText(file) ?? "");
    for (final (index, match) in matches.indexed) {
      final tag = match[1]?.toLowerCase();
      if (tag == null || !_targetTags.contains(tag)) continue;
      final attributes = _attributes(match[2]!);
      final id = attributes["id"];
      if (id == null || id.isEmpty) continue;
      found.add(
        SkinCursorTarget(file, index, tag, id, attributes["cursor"]),
      );
    }
  }
  return found;
}

/// The id of the `cursor` element that names the file [path], or null.
String? skinCursorId(SkinFiles files, String path) {
  for (final file in files.paths) {
    if (!file.toLowerCase().endsWith(".xml")) continue;
    for (final match in _tag.allMatches(files.readText(file) ?? "")) {
      if (match[1]?.toLowerCase() != "cursor") continue;
      final attributes = _attributes(match[2]!);
      if (attributes["file"]?.toLowerCase() == path.toLowerCase()) {
        return attributes["id"];
      }
    }
  }
  return null;
}

/// [text] with the `cursor` of its [index]th start tag set to [cursor], or
/// taken off when [cursor] is null. The rest of the text is left as it is.
String withSkinCursor(String text, int index, String? cursor) {
  final matches = _tag.allMatches(text).toList();
  if (index < 0 || index >= matches.length) return text;
  final match = matches[index];
  var tag = match[0]!;
  tag = tag.replaceFirst(
    RegExp(r"""\s+cursor\s*=\s*(?:"[^"]*"|'[^']*')""", caseSensitive: false),
    "",
  );
  if (cursor != null) {
    final end = tag.endsWith("/>") ? tag.length - 2 : tag.length - 1;
    final head = tag.substring(0, end).trimRight();
    final space = tag.substring(head.length, end);
    tag = '$head cursor="$cursor"$space${tag.substring(end)}';
  }
  return text.replaceRange(match.start, match.end, tag);
}
