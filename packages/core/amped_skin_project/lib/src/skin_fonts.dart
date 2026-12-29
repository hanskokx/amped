import "skin_files.dart";
import "skin_xml_insert.dart";

/// The suffixes of the font files a modern skin can load.
const List<String> skinFontSuffixes = [".ttf", ".otf"];

/// Whether [bytes] begin as a TrueType or OpenType font does.
bool isSkinFontData(List<int> bytes) {
  if (bytes.length < 4) return false;
  final tag = String.fromCharCodes(bytes.take(4));
  return const {"\x00\x01\x00\x00", "OTTO", "true", "ttcf"}.contains(tag);
}

final RegExp _fontId = RegExp(
  r"""<(?:truetype|bitmap)font\b[^>]*?\bid\s*=\s*["']([^"']*)["']""",
  caseSensitive: false,
);

/// The text of `skin.xml` with a `truetypefont` element for the font file
/// [path], its id the file's name or, where that is taken, the name and a
/// number. Null when an element names the file already, or there is no
/// `skin.xml` to put one in.
String? skinXmlWithFont(SkinFiles files, String path) {
  final xmlPath = files.resolve("skin.xml");
  final text = xmlPath == null ? null : files.readText(xmlPath);
  if (text == null) return null;
  if (text.toLowerCase().contains('file="${path.toLowerCase()}"')) return null;
  final base = path.split("/").last;
  final cut = base.lastIndexOf(".");
  final name = cut > 0 ? base.substring(0, cut) : base;
  final taken = {
    for (final other in files.paths)
      if (other.toLowerCase().endsWith(".xml"))
        for (final match in _fontId.allMatches(files.readText(other) ?? ""))
          match[1]!.toLowerCase(),
  };
  var id = name;
  for (var i = 2; taken.contains(id.toLowerCase()); i++) {
    id = "$name$i";
  }
  return skinXmlWithElement(text, '<truetypefont id="$id" file="$path"/>');
}
