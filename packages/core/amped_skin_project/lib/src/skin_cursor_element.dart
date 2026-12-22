import "skin_files.dart";

/// The text of a modern skin's `skin.xml` with a `cursor` element naming the
/// file [path], so that an object can use it as `cursor="<id>"`. The id is
/// the file's name without its suffix. Null when there is no `skin.xml` with
/// an end tag to add it to, or the file is already named.
String? skinXmlWithCursor(SkinFiles files, String path) {
  final xmlPath = files.resolve("skin.xml");
  final text = xmlPath == null ? null : files.readText(xmlPath);
  if (text == null) return null;
  if (text.toLowerCase().contains('file="${path.toLowerCase()}"')) return null;
  final base = path.split("/").last;
  final id = base.substring(0, base.lastIndexOf("."));
  final element = '<cursor id="$id" file="$path"/>';
  final elements = text.lastIndexOf("</elements>");
  if (elements >= 0) {
    return "${text.substring(0, elements)}  $element\n  "
        "${text.substring(elements)}";
  }
  // Before the end of the root element.
  final end = text.lastIndexOf("</");
  if (end < 0) return null;
  return "${text.substring(0, end)}  <elements>\n    $element\n  </elements>\n"
      "${text.substring(end)}";
}

/// [text] with each `file` attribute that names [from] naming [to] instead.
String repointedCursorFile(String text, String from, String to) =>
    text.replaceAll(
      RegExp('file="${RegExp.escape(from)}"', caseSensitive: false),
      'file="$to"',
    );
