import "package:amped_skin_project/amped_skin_project.dart";
import "package:test/test.dart";

const _xml = """
<!-- <bitmap id="old" file="a.png"/> -->
<bitmap id="play" file="a.png" x="4" y="2" w="8" h="6"/>
<bitmap id="all" file="../root.png"/>
<bitmap id="gone" file="gone.png"/>
<button image="play" x="0"/>
<layer image="nothing"/>
text
""";

void main() {
  final project = SkinProject.blank(SkinKind.modern, "S")
    ..files.writeText("xml/ui.xml", _xml)
    ..files.writeText("xml/a.png", "x")
    ..files.writeText("root.png", "x");

  test("the bitmaps of the XML that name a file of the skin", () {
    final found = skinBitmaps(project.files);
    expect(found.map((b) => (b.id, b.file)), [
      ("play", "xml/a.png"),
      ("all", "root.png"),
    ]);
    final play = found.first;
    expect(
      (play.x, play.y, play.w, play.h, play.line, play.column),
      (
        4,
        2,
        8,
        6,
        2,
        1,
      ),
    );
    expect(_xml.substring(play.offset, play.end), endsWith('h="6"/>'));
    expect(found.last.w, isNull);
  });

  test("what an element at an offset is about", () {
    String? at(String needle) => skinBitmapAt(
      project.files,
      "xml/ui.xml",
      _xml,
      _xml.indexOf(needle) + 1,
    )?.id;
    expect(at('<bitmap id="all"'), "all");
    expect(at("<button"), "play");
    expect(at("<layer"), isNull);
    expect(at("text"), isNull);
    expect(at('<bitmap id="gone"'), isNull);
  });
}
