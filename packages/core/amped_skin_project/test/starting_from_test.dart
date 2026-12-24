import "dart:io";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:test/test.dart";

void main() {
  final bytes = File(
    "../amped_wasabi/assets/skins/Amped-Modern.wal",
  ).readAsBytesSync();

  test("a skin that starts from another has its files and its own name", () {
    final project = SkinProject.startingFrom(bytes, "Night & <Day>");
    expect(project.name, "Night & <Day>");
    expect(
      project.files.readText("skin.xml"),
      contains("<name>Night &amp; &lt;Day&gt;</name>"),
    );
    expect(project.files.exists("xml/player-normal.xml"), isTrue);
  });
}
