import "dart:io";

import "package:amped_wasabi/src/xml.dart";
import "package:archive/archive.dart";
import "package:flutter_test/flutter_test.dart";

import "../tool/gen_skin_schema.dart";

/// Whether `xmllint` can be run. Starting a missing program throws.
bool _hasXmllint() {
  try {
    return Process.runSync("xmllint", ["--version"]).exitCode == 0;
  } on ProcessException {
    return false;
  }
}

/// The elements Amped-Modern uses that the loader does not interpret: the
/// original player's widgets Amped has no counterpart for, and extension tags
/// that carry a prefix. The schema does not know them, and the test keeps
/// this list honest (an entry nothing uses is an error).
const Set<String> _notUnderstood = {
  "edit",
  "grid",
  "guiobject",
  "layoutstatus",
  "list",
  "playlistpro",
  "progressgrid",
  "rect",
};

void main() {
  final schemaFile = File(schemaPath);

  test("the committed schema is what the generator makes from the loader", () {
    expect(
      schemaFile.readAsStringSync(),
      renderSchema(scanLoader(".")),
      reason: "run: dart run tool/gen_skin_schema.dart",
    );
  });

  test("the committed Dart table is what the generator makes", () {
    expect(
      File(tablePath).readAsStringSync(),
      renderTable(scanLoader(".")),
      reason: "run: dart run tool/gen_skin_schema.dart",
    );
  });

  test("the loader's structural elements and attributes are in it", () {
    final knowledge = scanLoader(".");
    expect(
      knowledge.elements,
      containsAll([
        "bitmap",
        "color",
        "container",
        "groupdef",
        "layout",
        "layer",
        "button",
        "script",
        "include",
      ]),
    );
    expect(
      knowledge.attributes,
      containsAll(["id", "file", "x", "y", "w", "h", "relatw", "image"]),
    );
  });

  group("Amped-Modern", () {
    late List<(String, List<XmlNode>)> files;
    late Set<String> declared;

    setUpAll(() {
      final archive = ZipDecoder().decodeBytes(
        File("assets/skins/Amped-Modern.wal").readAsBytesSync(),
      );
      files = [
        for (final f in archive.files)
          if (f.isFile && f.name.toLowerCase().endsWith(".xml"))
            (f.name, parseXmlFragment(String.fromCharCodes(f.content))),
      ];
      declared = {
        for (final m in RegExp(
          r'<xs:element name="([^"]+)"',
        ).allMatches(schemaFile.readAsStringSync()))
          m.group(1)!.toLowerCase(),
      };
    });

    Iterable<XmlNode> walk(Iterable<XmlNode> nodes) sync* {
      for (final node in nodes) {
        yield node;
        // The fields of skininfo are free text.
        if (node.tag != "skininfo") yield* walk(node.children);
      }
    }

    test("reads skin.xml and its includes", () {
      expect(files.map((f) => f.$1), contains("skin.xml"));
      expect(files.length, greaterThan(20));
    });

    test("every element is one the schema declares, or a known exception", () {
      final unknown = <String>{};
      final used = <String>{};
      for (final (_, nodes) in files) {
        for (final node in walk(nodes)) {
          if (node.tag.startsWith("#") ||
              node.tag.contains(":") ||
              declared.contains(node.tag)) {
            continue;
          }
          if (_notUnderstood.contains(node.tag)) {
            used.add(node.tag);
          } else {
            unknown.add(node.tag);
          }
        }
      }
      expect(unknown, isEmpty);
      expect(_notUnderstood.difference(used), isEmpty);
    });

    test("an XSD validator accepts the skin as the schema describes it", () {
      if (!_hasXmllint()) {
        markTestSkipped("xmllint is not installed");
        return;
      }
      final temp = Directory.systemTemp.createTempSync("skin_schema");
      addTearDown(() => temp.deleteSync(recursive: true));
      for (final (name, nodes) in files) {
        final out = StringBuffer("<WasabiXML>");
        void write(XmlNode node) {
          // What the schema does not describe: unknown and prefixed tags.
          if (node.tag.startsWith("#") ||
              node.tag.contains(":") ||
              !declared.contains(node.tag)) {
            return;
          }
          out.write("<${node.tag}");
          for (final MapEntry(:key, :value) in node.attributes.entries) {
            if (key.startsWith("#") ||
                !RegExp(r"^[a-z_][\w.-]*$").hasMatch(key)) {
              continue;
            }
            final escaped = value
                .replaceAll("&", "&amp;")
                .replaceAll('"', "&quot;")
                .replaceAll("<", "&lt;");
            out.write(' $key="$escaped"');
          }
          out.write(">");
          node.children.forEach(write);
          out.write("</${node.tag}>");
        }

        nodes.forEach(write);
        out.write("</WasabiXML>");
        final file = File("${temp.path}/${name.replaceAll("/", "_")}")
          ..writeAsStringSync(out.toString());
        final result = Process.runSync("xmllint", [
          "--noout",
          "--schema",
          schemaFile.path,
          file.path,
        ]);
        expect(result.exitCode, 0, reason: "$name: ${result.stderr}");
      }
    });
  });

  test("an XSD validator rejects an element the loader does not know", () {
    if (!_hasXmllint()) {
      markTestSkipped("xmllint is not installed");
      return;
    }
    final temp = Directory.systemTemp.createTempSync("skin_schema");
    addTearDown(() => temp.deleteSync(recursive: true));
    final file = File("${temp.path}/bad.xml")
      ..writeAsStringSync("<WasabiXML><bitmapp/></WasabiXML>");
    expect(
      Process.runSync("xmllint", [
        "--noout",
        "--schema",
        schemaFile.path,
        file.path,
      ]).exitCode,
      isNot(0),
    );
  });
}
