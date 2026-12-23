import "package:amped_skin_project/amped_skin_project.dart";
import "package:test/test.dart";

const String _xml = """
<bitmap id="play" file="play.png"/>
<groupdef id="player">
  <button id="Play.Button" image="play" action="play"/>
</groupdef>
<group id="player"/>
<!-- <button id="play.button"/> -->
""";
const String _script = '''
// "play.button"
getObject("play.button");
''';

SkinFiles _files() => SkinFiles()
  ..writeText("skin.xml", _xml)
  ..writeText("a.m", _script);

List<String> _uses(SkinFiles files, SkinId id) => [
  for (final use in skinIdUses(files, id))
    "${use.path} ${files.readText(use.path)!.substring(use.offset, use.offset + use.length)}",
];

void main() {
  test("an object's id is found in XML and in scripts' strings", () {
    final files = _files();
    final id = skinIdAt(files, "a.m", _script.indexOf('("') + 3)!;
    expect(id.kind, SkinIdKind.object);
    expect(
      _uses(files, id),
      unorderedEquals(["skin.xml Play.Button", "a.m play.button"]),
    );
  });

  test("a bitmap's id is not an action of the same word", () {
    final files = _files();
    final id = skinIdAt(files, "skin.xml", _xml.indexOf('image="') + 8)!;
    expect(id.kind, SkinIdKind.bitmap);
    expect(_uses(files, id), ["skin.xml play", "skin.xml play"]);
  });

  test("a group's id goes with the groups made of it", () {
    final files = _files();
    final id = skinIdAt(files, "skin.xml", _xml.indexOf('"player"') + 2)!;
    expect(_uses(files, id), ["skin.xml player", "skin.xml player"]);
  });

  test("what nothing declares is no id", () {
    final files = _files();
    expect(skinIdAt(files, "skin.xml", _xml.indexOf("action=") + 9), isNull);
    expect(skinIdAt(files, "a.m", 0), isNull);
  });
}
