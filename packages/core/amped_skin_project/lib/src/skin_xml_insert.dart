/// [text] with [element] put in its last `<elements>`, or in one made at the
/// end of the root element. Null when there is nowhere to put it.
String? skinXmlWithElement(String text, String element) {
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
