import "dart:typed_data";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:archive/archive.dart";
import "package:test/test.dart";

void main() {
  test("a project file keeps the skin, its layers and what was open", () {
    final project = SkinProject.blank(SkinKind.modern, "Mine")
      ..files.write(
        "art/a.png",
        [1, 2],
        modified: DateTime.fromMillisecondsSinceEpoch(5000),
      );
    final png = Uint8List.fromList([9, 8, 7]);
    final read = SkinStudioFile.decode(
      SkinStudioFile(
        project,
        layers: {
          "art/a.png": [
            SkinLayer(name: "", png: png),
            SkinLayer(
              name: "Top",
              png: png,
              visible: false,
              opacity: 0.5,
              mask: SkinMask(png),
              group: const SkinLayerGroup(id: 1, name: "G", opacity: 0.25),
              art: const {"type": "shape"},
            ),
          ],
        },
        openPaths: const ["skin.xml"],
        activePath: "skin.xml",
        breakpoints: const [("scripts/a.m", 3)],
      ).encode(),
    )!;
    expect(read.project.kind, SkinKind.modern);
    expect(read.project.name, "Mine");
    expect(read.project.files.paths, project.files.paths);
    expect(
      read.project.files.modified("art/a.png"),
      DateTime.fromMillisecondsSinceEpoch(5000),
    );
    final top = read.layers["art/a.png"]!.last;
    expect((top.name, top.visible, top.opacity), ("Top", false, 0.5));
    expect(top.png, png);
    expect(top.mask, SkinMask(png));
    expect(read.openPaths, ["skin.xml"]);
    expect(read.activePath, "skin.xml");
    expect(read.breakpoints, [("scripts/a.m", 3)]);
  });

  test("what is not a project file is not read", () {
    expect(SkinStudioFile.decode(Uint8List.fromList([1, 2, 3])), isNull);
    final skin = SkinProject.blank(SkinKind.modern, "x").exportArchive();
    expect(SkinStudioFile.decode(skin), isNull);
    final other = Archive()..add(ArchiveFile("studio.json", 2, "{}".codeUnits));
    expect(SkinStudioFile.decode(ZipEncoder().encodeBytes(other)), isNull);
  });

  test("keeps the guides and the part map of each picture", () {
    const marks = SkinMarks(columns: [12], rows: [3, 40], map: false);
    final file = SkinStudioFile(
      SkinProject.blank(SkinKind.classic, "Sample"),
      marks: {"main.bmp": marks},
    );
    expect(SkinStudioFile.decode(file.encode())!.marks, {"main.bmp": marks});
  });
}
