import "package:amped_skin_project/amped_skin_project.dart";
import "package:test/test.dart";

void main() {
  final project = SkinProject.blank(SkinKind.modern, "S")
    ..files.writeText("scripts/a.maki", "x")
    ..files.writeText(
      "xml/shared.xml",
      '<bitmap id="btn.play" file="play.png"/>\n'
          '<groupdef id="player.body"/>\n'
          '<cursor id="hand" file="hand.cur"/>\n'
          '<truetypefont id="title" file="t.ttf"/>',
    )
    ..files.writeText("xml/play.png", "x");

  // What completes where "|" is, and the word it replaces.
  (List<String>, String) at(String source, {String path = "skin.xml"}) {
    final offset = source.indexOf("|");
    final text = source.replaceFirst("|", "");
    final found = completeSkinXml(project.files, path, text, offset);
    return (
      [for (final c in found.completions) c.label],
      found.completions.isEmpty ? "" : text.substring(found.start, offset),
    );
  }

  group("completion", () {
    test("of element names, filtered by what is typed", () {
      final (labels, prefix) = at("<WasabiXML><toggl|");
      expect(labels, ["togglebutton"]);
      expect(prefix, "toggl");
      expect(at("<|").$1, containsAll(["layer", "script"]));
    });

    test("of the open element after </", () {
      expect(at("<a><layout id='x'><layer/></la|").$1, ["layout"]);
      expect(at("</|").$1, isEmpty);
    });

    test("of attributes, the usual first and the written ones left out", () {
      final (labels, prefix) = at('<button id="a" |');
      expect(labels.take(2), ["x", "y"]);
      expect(labels, isNot(contains("id")));
      expect(prefix, "");
      expect(at("<script fi|").$1, ["file", "filled", "fitparent"]);
      final added = completeSkinXml(
        project.files,
        "skin.xml",
        "<script fi",
        10,
      );
      expect(added.completions.first.insertText, 'file=""');
      expect(added.completions.first.caretBack, 1);
    });

    test("of ids and files inside quotes", () {
      expect(at('<button image="bt|').$1, ["btn.play"]);
      expect(at('<group id="|').$1, ["player.body"]);
      expect(at('<layer cursor="|').$1, ["hand"]);
      expect(at('<text font="|').$1, ["title"]);
      expect(at('<script file="|').$1, ["scripts/a.maki"]);
      expect(at('<bitmap file="|', path: "xml/shared.xml").$1, ["play.png"]);
      expect(at('<button action="|').$1, isEmpty);
    });

    test("nothing in text or in a comment", () {
      expect(at("<a>te|").$1, isEmpty);
      expect(at("<a><!-- <lay|").$1, isEmpty);
    });
  });

  test("a script element naming no file is found at its place", () {
    const xml =
        '<!-- <script file="gone.maki"/> -->\n'
        '<script id="a" file="scripts/a.maki"/>\n'
        '<script id="b"\n  file="scripts/b.maki"/>\n'
        r'<include file="@SKINPATH@/x.xml"/>';
    final missing = skinXmlMissingFiles(project.files, "skin.xml", xml);
    expect(missing.map((m) => (m.tag, m.file, m.line, m.column)), [
      ("script", "scripts/b.maki", 4, 9),
    ]);
    expect(xml.substring(missing.single.offset), startsWith("scripts/b.maki"));
  });
}
