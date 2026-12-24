import "package:amped_skin_project/amped_skin_project.dart";
import "package:test/test.dart";

const String _xml = """
<include file="player-normal.xml"/>
<bitmap id="play" file="art\\Play.png"/>
<groupdef id="player">
  <button id="play.button" image="Play" cursor="hand"/>
</groupdef>
<cursor id="hand" file="/missing.cur"/>
<group id="player"/>
<!-- <include file="player-normal.xml"/> -->
""";

SkinFiles _files() => SkinFiles()
  ..writeText("xml/skin.xml", _xml)
  ..writeText("xml/player-normal.xml", "<groupdef id='other'/>")
  ..writeText("art/play.png", "");

// The link under the first character of [word], found after [after].
SkinXmlLink? _at(String after, String word) => skinXmlLinkAt(
  _files(),
  "xml/skin.xml",
  _xml.indexOf(word, _xml.indexOf(after)) + 1,
);

void main() {
  test("a file is found beside the XML", () {
    final link = _at("<include", "player-normal")!;
    expect(link.path, "xml/player-normal.xml");
    expect(link.offset, isNull);
  });

  test("a file is found from the root, whatever its case and slashes", () {
    expect(_at("<bitmap", "art")!.path, "art/play.png");
  });

  test("an id leads to where it is declared", () {
    final link = _at("image=", "Play")!;
    expect(link.path, "xml/skin.xml");
    expect(link.offset, _xml.indexOf('id="play"') + 4);
  });

  test("a group leads to its definition", () {
    expect(_at("<group id", "player")!.offset, _xml.indexOf('"player">') + 1);
  });

  test("a cursor leads to its element", () {
    expect(_at("cursor=", "hand")!.offset, _xml.indexOf('"hand" file') + 1);
  });

  test("a declaration is shown with the comment above it", () {
    final files = SkinFiles()
      ..writeText("a.xml", """
<!-- The button that
     plays. -->
<bitmap id="play"
  file="p.png"/>
<!-- Far off. -->

<bitmap id="stop" file="p.png"/>
<layer image="play"/>
<layer image="stop"/>
""")
      ..writeText("p.png", "");
    final text = files.readText("a.xml")!;
    SkinXmlDoc doc(String after) => skinXmlDoc(
      files,
      skinXmlLinkAt(files, "a.xml", text.indexOf(after) + after.length)!,
    );
    expect(doc('image="play').code, '<bitmap id="play" file="p.png"/>');
    expect(doc('image="play').comment, "The button that\nplays.");
    expect(doc('image="stop').comment, isNull);
    expect(doc('file="p').code, "");
  });

  test("nothing else is a link", () {
    expect(_at("<button", "button"), isNull, reason: "an element's name");
    expect(_at("<groupdef", "player"), isNull, reason: "a declaration");
    expect(_at("<cursor", "/missing"), isNull, reason: "no such file");
    expect(_at("<!--", "player-normal"), isNull, reason: "a comment");
  });
}
