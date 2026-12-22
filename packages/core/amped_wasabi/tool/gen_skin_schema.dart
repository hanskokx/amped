// Generates schema/wasabi-skin.xsd, an XML Schema for modern skin files,
// from the loader's own source.
//
//     dart run tool/gen_skin_schema.dart          # writes the file
//     dart run tool/gen_skin_schema.dart --check  # exits 1 when it is stale
//
// The loader (lib/src) has no table of elements: it switches on `tag` and
// reads attributes by name. This tool reads those places, so a tag or an
// attribute the loader starts to understand shows up in the schema by running
// it again, and `test/skin_schema_test.dart` fails until that is done.
import "dart:io";

/// The folder of the loader's source, relative to the package.
const String sourceFolder = "lib/src";

/// Where the schema is written, relative to the package.
const String schemaPath = "schema/wasabi-skin.xsd";

/// Elements the loader handles in a way the scan cannot see: `include` is
/// resolved while the files are read.
const Set<String> _readElsewhere = {"include"};

/// The same element and attribute names as a Dart table, for the studio's XML
/// completion, relative to the package. `amped_skin_project` is pure Dart and
/// cannot depend on the loader.
const String tablePath =
    "../amped_skin_project/lib/src/skin_xml_elements.g.dart";

/// The root element of a skin file. The loader reads any wrapper the same way,
/// and skins write this one, so the schema names it in this exact case.
const String rootElement = "WasabiXML";

/// An element whose children are free text fields (`<name>`, `<author>`):
/// the loader keeps the text of every child.
const String _freeElement = "skininfo";

/// What the loader knows of modern skin XML.
class SkinXmlKnowledge {
  SkinXmlKnowledge(this.elements, this.attributes);

  /// Lower-cased element names, sorted.
  final List<String> elements;

  /// Lower-cased attribute names, sorted.
  final List<String> attributes;
}

/// Reads the loader's source files under [packageRoot].
SkinXmlKnowledge scanLoader(String packageRoot) {
  final elements = <String>{..._readElsewhere};
  final attributes = <String>{};
  final files =
      Directory("$packageRoot/$sourceFolder")
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith(".dart"))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    final text = file.readAsStringSync();
    _scanElements(text, elements);
    _scanAttributes(text, attributes);
  }
  return SkinXmlKnowledge(
    elements.toList()..sort(),
    attributes.toList()..sort(),
  );
}

final RegExp _tagName = RegExp(r"^[a-z][a-z0-9_]*(?::[a-z0-9_]+)*$");

void _scanElements(String text, Set<String> into) {
  // `node.tag == "x"`, `object.tag != "x"`.
  for (final m in RegExp(r'\.tag\s*[!=]=\s*"([^"]+)"').allMatches(text)) {
    into.add(m.group(1)!);
  }
  // `WasabiObject("x", ...)`.
  for (final m in RegExp(r'WasabiObject\(\s*"([^"]+)"').allMatches(text)) {
    into.add(m.group(1)!);
  }
  // The labels of each `switch (<something>.tag)`.
  for (final m in RegExp(
    r"switch\s*\(\s*[\w.!?]*\.tag\s*\)\s*\{",
  ).allMatches(text)) {
    final end = _matching(text, m.end - 1);
    final body = text.substring(m.end, end);
    var depth = 0;
    final labels = StringBuffer();
    // Only the labels of this switch, not those of one nested in a case.
    for (var i = 0; i < body.length; i++) {
      final c = body[i];
      if (c == "{" || c == "(" || c == "[") depth++;
      if (c == "}" || c == ")" || c == "]") depth--;
      if (depth == 0 &&
          body.startsWith("case ", i) &&
          (i == 0 || RegExp(r"\s").hasMatch(body[i - 1]))) {
        final colon = body.indexOf(":", i);
        if (colon > 0) labels.writeln(body.substring(i, colon));
      }
    }
    for (final s in RegExp(r'"([^"]+)"').allMatches(labels.toString())) {
      into.add(s.group(1)!);
    }
  }
  // The original player's own abstraction layer is not part of a skin's
  // vocabulary here.
  into.removeWhere(
    (e) => !_tagName.hasMatch(e) || e.endsWith("abstractionlayer"),
  );
}

/// The index of the bracket that closes the one at [open].
int _matching(String text, int open) {
  var depth = 0;
  for (var i = open; i < text.length; i++) {
    if (text[i] == "{") depth++;
    if (text[i] == "}" && --depth == 0) return i;
  }
  return text.length;
}

/// Receivers whose `["name"]` is an attribute of a skin element: the XML
/// node, the object built from it, and the variables the loader names them.
const Set<String> _receivers = {
  "node",
  "object",
  "child",
  "def",
  "group",
  "layout",
  "bucket",
  "peer",
  "page",
  "attributes",
  "root",
  "c",
  "use",
  "parent",
};

void _scanAttributes(String text, Set<String> into) {
  for (final m in RegExp(
    r'([A-Za-z_][\w.]*)\["([a-z][a-z0-9_]*)"\]',
  ).allMatches(text)) {
    final receiver = m.group(1)!.split(".").last;
    if (_receivers.contains(receiver)) into.add(m.group(2)!);
  }
  for (final m in RegExp(
    r'\.(?:intAttr|boolAttr|optInt|strAttr)\(\s*"([a-z][a-z0-9_]*)"',
  ).allMatches(text)) {
    into.add(m.group(1)!);
  }
}

/// The schema for [knowledge], as text.
String renderSchema(SkinXmlKnowledge knowledge) {
  final out = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln("<!--")
    ..writeln(
      "  XML Schema for modern skin files: skin.xml and the files it includes.",
    )
    ..writeln(
      "  Generated by tool/gen_skin_schema.dart from the skin loader of",
    )
    ..writeln("  amped_wasabi. Do not edit; run the tool again.")
    ..writeln("-->")
    ..writeln('<xs:schema xmlns:xs="http://www.w3.org/2001/XMLSchema"')
    ..writeln('           elementFormDefault="qualified">')
    ..writeln()
    ..writeln('  <xs:attributeGroup name="skinAttributes">');
  for (final a in knowledge.attributes) {
    out.writeln('    <xs:attribute name="$a" type="xs:string"/>');
  }
  out
    ..writeln('    <xs:anyAttribute processContents="lax"/>')
    ..writeln("  </xs:attributeGroup>")
    ..writeln()
    ..writeln('  <xs:group name="skinContent">')
    ..writeln("    <xs:choice>");
  for (final e in knowledge.elements.where((e) => !e.contains(":"))) {
    out.writeln('      <xs:element ref="$e"/>');
  }
  out
    ..writeln('      <xs:any namespace="##other" processContents="lax"/>')
    ..writeln("    </xs:choice>")
    ..writeln("  </xs:group>")
    ..writeln()
    ..writeln('  <xs:complexType name="skinElement" mixed="true">')
    ..writeln("    <xs:sequence>")
    ..writeln(
      '      <xs:group ref="skinContent" minOccurs="0" maxOccurs="unbounded"/>',
    )
    ..writeln("    </xs:sequence>")
    ..writeln('    <xs:attributeGroup ref="skinAttributes"/>')
    ..writeln("  </xs:complexType>")
    ..writeln()
    ..writeln('  <xs:complexType name="skinInfo" mixed="true">')
    ..writeln("    <xs:sequence>")
    ..writeln(
      '      <xs:any minOccurs="0" maxOccurs="unbounded" namespace="##local" processContents="skip"/>',
    )
    ..writeln("    </xs:sequence>")
    ..writeln('    <xs:attributeGroup ref="skinAttributes"/>')
    ..writeln("  </xs:complexType>")
    ..writeln();
  out
    ..writeln('  <xs:element name="$rootElement" type="skinElement"/>')
    ..writeln();
  for (final e in knowledge.elements.where((e) => !e.contains(":"))) {
    out.writeln(
      '  <xs:element name="$e" type="${e == _freeElement ? "skinInfo" : "skinElement"}"/>',
    );
  }
  out.writeln("</xs:schema>");
  return out.toString();
}

/// [knowledge] as the Dart table at [tablePath].
String renderTable(SkinXmlKnowledge knowledge) {
  String list(String name, List<String> items) =>
      "const List<String> $name = [\n"
      '${items.map((i) => '  "$i",\n').join()}];\n';
  final elements = [
    for (final e in knowledge.elements)
      if (!e.contains(":")) e,
  ];
  return "// GENERATED by amped_wasabi/tool/gen_skin_schema.dart. Do not edit.\n"
      "\n"
      "/// The elements a modern skin's XML may use.\n"
      "${list("skinXmlElements", elements)}"
      "\n"
      "/// The attributes the skin loader reads, on whichever element.\n"
      "${list("skinXmlAttributes", knowledge.attributes)}";
}

void main(List<String> arguments) {
  final root = File(Platform.script.toFilePath()).parent.parent.path;
  final knowledge = scanLoader(root);
  final made = {
    schemaPath: renderSchema(knowledge),
    tablePath: renderTable(knowledge),
  };
  for (final MapEntry(key: path, value: text) in made.entries) {
    final file = File("$root/$path");
    if (arguments.contains("--check")) {
      if (!file.existsSync() || file.readAsStringSync() != text) {
        stderr.writeln(
          "$path is stale: run dart run tool/gen_skin_schema.dart",
        );
        exit(1);
      }
      continue;
    }
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(text);
  }
}
