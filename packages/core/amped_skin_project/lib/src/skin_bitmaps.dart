import "skin_files.dart";

/// A `bitmap` element of a modern skin: the picture it cuts from an image
/// file, and where it is written.
class SkinBitmap {
  const SkinBitmap({
    required this.id,
    required this.xmlPath,
    required this.file,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    required this.offset,
    required this.end,
    required this.line,
    required this.column,
  });

  final String id;

  /// The XML file the element is in.
  final String xmlPath;

  /// The image it names, as a path of the skin.
  final String file;

  /// The rectangle cut from the image; a side left out runs to the edge.
  final int x;
  final int y;
  final int? w;
  final int? h;

  /// Where the element is in the text of [xmlPath]: from its `<` to past its
  /// `>`, and the line and column (from 1) of the `<`.
  final int offset;
  final int end;
  final int line;
  final int column;
}

final RegExp _comment = RegExp(r"<!--[\s\S]*?(?:-->|$)");
final RegExp _element = RegExp(
  r"""<[A-Za-z_][\w:.-]*(?:\s+[\w:.#-]+\s*=\s*(?:"[^"]*"|'[^']*'))*\s*/?>""",
);
final RegExp _attribute = RegExp(
  r"""([\w:.#-]+)\s*=\s*(?:"([^"]*)"|'([^']*)')""",
);

/// [text] with its comments blanked, keeping offsets and lines.
String _blank(String text) => text.replaceAllMapped(
  _comment,
  (m) => m[0]!.replaceAll(RegExp(r"[^\n]"), " "),
);

Map<String, String> _attributes(String element) => {
  for (final m in _attribute.allMatches(element))
    m[1]!.toLowerCase(): m[2] ?? m[3]!,
};

/// The `bitmap` elements of the XML [text] at [path] whose image is a file of
/// the skin. A file is looked for beside the XML, then from the root.
List<SkinBitmap> skinBitmapsIn(SkinFiles files, String path, String text) {
  final blanked = _blank(text);
  final folder = path.contains("/")
      ? path.substring(0, path.lastIndexOf("/") + 1)
      : "";
  final found = <SkinBitmap>[];
  for (final match in _element.allMatches(blanked)) {
    final element = match[0]!;
    if (!element.toLowerCase().startsWith(RegExp(r"<bitmap[\s/>]"))) continue;
    final attributes = _attributes(element);
    final id = attributes["id"];
    final named = attributes["file"];
    if (id == null || named == null) continue;
    final file = files.resolve("$folder$named") ?? files.resolve(named);
    if (file == null) continue;
    final before = blanked.substring(0, match.start);
    int? number(String name) => int.tryParse(attributes[name]?.trim() ?? "");
    found.add(
      SkinBitmap(
        id: id,
        xmlPath: path,
        file: file,
        x: number("x") ?? 0,
        y: number("y") ?? 0,
        w: number("w"),
        h: number("h"),
        offset: match.start,
        end: match.end,
        line: "\n".allMatches(before).length + 1,
        column: match.start - before.lastIndexOf("\n"),
      ),
    );
  }
  return found;
}

/// Every `bitmap` element of the skin's XML files.
List<SkinBitmap> skinBitmaps(SkinFiles files) => [
  for (final path in files.paths)
    if (path.toLowerCase().endsWith(".xml"))
      ...skinBitmapsIn(files, path, files.readText(path) ?? ""),
];

/// The bitmap that the element at [offset] of the XML [text] at [path] is
/// about: the `bitmap` element itself, or the one that another element shows
/// (`image`, `thumb`, `background` and the like). Null when there is none.
SkinBitmap? skinBitmapAt(
  SkinFiles files,
  String path,
  String text,
  int offset,
) {
  for (final match in _element.allMatches(_blank(text))) {
    if (match.start > offset) break;
    if (offset > match.end) continue;
    final element = match[0]!;
    final attributes = _attributes(element);
    if (element.toLowerCase().startsWith(RegExp(r"<bitmap[\s/>]"))) {
      return skinBitmapsIn(
        files,
        path,
        text,
      ).where((b) => b.offset == match.start).firstOrNull;
    }
    for (final name in const [
      "image",
      "background",
      "thumb",
      "downimage",
      "hoverimage",
      "activeimage",
      "downthumb",
      "hoverthumb",
    ]) {
      final id = attributes[name]?.toLowerCase();
      if (id == null) continue;
      // The last definition of an id is the one in use.
      final shown = skinBitmaps(
        files,
      ).where((b) => b.id.toLowerCase() == id).lastOrNull;
      if (shown != null) return shown;
    }
    return null;
  }
  return null;
}
