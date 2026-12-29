import "dart:convert";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:archive/archive.dart";
import "package:test/test.dart";

SkinProject _project(SkinKind kind, Map<String, String> files) => SkinProject(
  kind: kind,
  name: "Test",
  files: SkinFiles({
    for (final MapEntry(:key, :value) in files.entries) key: utf8.encode(value),
  }),
);

Map<String, String> _exported(SkinProject project) => {
  for (final file
      in ZipDecoder().decodeBytes(project.exportArchive(onlyUsed: true)).files)
    file.name: utf8.decode(file.content, allowMalformed: true),
};

void main() {
  group("a modern skin", () {
    test("leaves out every file the skin does not use", () {
      final project = _project(SkinKind.modern, {
        "skin.xml":
            '<WasabiXML><elements><bitmap id="a" file="img/used.png"/> '
            '<truetypefont id="title" file="fonts/used.ttf"/> '
            '<truetypefont id="spare" file="fonts/spare.ttf"/> '
            '</elements><text font="title"/> '
            '<!-- <bitmap id="b" file="img/old.png"/> --></WasabiXML>',
        "img/used.png": "",
        "img/old.png": "",
        "img/extra.png": "",
        "fonts/used.ttf": "",
        "fonts/spare.ttf": "",
        "fonts/loose.otf": "",
        "license.txt": "free",
        "scripts/s.m": "",
        "old.xml": '<bitmap file="img/extra.png"/>',
      });
      final files = _exported(project);
      expect(
        files.keys,
        unorderedEquals([
          "skin.xml",
          "img/used.png",
          "fonts/used.ttf",
          "license.txt",
        ]),
      );
      expect(files["skin.xml"], isNot(contains("spare")));
      expect(files["skin.xml"], contains('id="title"'));
      expect(
        project.unusedFiles(),
        [
          "fonts/loose.otf",
          "fonts/spare.ttf",
          "img/extra.png",
          "img/old.png",
          "old.xml",
          "scripts/s.m",
        ],
      );
      // The project keeps everything.
      expect(project.files.length, 10);
      expect(project.files.readText("skin.xml"), contains("spare"));
    });

    test("keeps what a script names, and a font it asks for", () {
      final project = _project(SkinKind.modern, {
        "skin.xml":
            '<WasabiXML><truetypefont id="lcd" file="lcd.ttf"/> '
            '<script file="s.maki"/></WasabiXML>',
        "s.maki": "FG\u0000\u0003\u0000lcd\u000c\u0000img/knob.pngA",
        "img/knob.png": "",
        "lcd.ttf": "",
      });
      expect(project.unusedFiles(), isEmpty);
    });

    test("follows includes, wildcards and what included files name", () {
      final project = _project(SkinKind.modern, {
        "skin.xml":
            '<WasabiXML><include file="xml/main.xml"/> '
            '<include file="widgets\\load\\*.xml"/></WasabiXML>',
        "xml/main.xml": '<bitmap id="a" file="a.png"/>',
        "xml/a.png": "",
        "widgets/load/one.xml": '<bitmap id="b" file="b.png"/>',
        "widgets/load/b.png": "",
        "widgets/other.xml": "",
      });
      expect(project.unusedFiles(), ["widgets/other.xml"]);
    });

    test("keeps every image where a script builds picture names", () {
      final project = _project(SkinKind.modern, {
        "skin.xml": '<WasabiXML><script file="s.maki"/></WasabiXML>',
        "s.maki": "FG\u0000\u0004\u0000.png",
        "digit1.png": "",
        "spare.ttf": "",
      });
      expect(project.unusedFiles(), ["spare.ttf"]);
    });

    test("keeps everything where a plugin's files may name them", () {
      final project = _project(SkinKind.modern, {
        "skin.xml":
            "<WasabiXML><include "
            'file="@WINAMPPATH@Plugins/ClassicPro/engine/load.xml"/>'
            "</WasabiXML>",
        "window/top.png": "",
      });
      expect(project.unusedFiles(), isEmpty);
    });

    test("keeps a screenshot and fonts the player asks for by id", () {
      final project = _project(SkinKind.modern, {
        "skin.xml":
            '<WasabiXML><truetypefont id="wasabi.font.default" file="d.ttf"/> '
            "</WasabiXML>",
        "screenshot.png": "",
        "d.ttf": "",
      });
      expect(project.unusedFiles(), isEmpty);
    });
  });

  test("takes a font declaration out of an old Latin-1 file", () {
    final project = SkinProject(
      kind: SkinKind.modern,
      name: "Old",
      files: SkinFiles({
        "skin.xml": latin1.encode(
          '<WasabiXML><!-- © --><truetypefont id="x" file="x.ttf"> '
          "</truetypefont></WasabiXML>",
        ),
        "x.ttf": const [],
      }),
    );
    final xml = ZipDecoder()
        .decodeBytes(project.exportArchive(onlyUsed: true))
        .files
        .single;
    expect(
      latin1.decode(xml.content),
      "<WasabiXML><!-- © --></WasabiXML>",
    );
  });

  test("a modern skin with no skin.xml keeps everything", () {
    expect(_project(SkinKind.modern, {"a.png": ""}).unusedFiles(), isEmpty);
  });

  test("a classic skin keeps only what the player reads", () {
    final project = _project(SkinKind.classic, {
      "main.bmp": "",
      "Skin/eqmain_iso.bmp": "",
      "video_logo.bmp": "",
      "mockup.png": "",
      "font.ttf": "",
      "pledit.txt": "",
      "normal.cur": "",
      "Skin/eqslid.ani": "",
      "other.cur": "",
      "readme.txt": "",
    });
    expect(project.unusedFiles(), [
      "font.ttf",
      "mockup.png",
      "other.cur",
    ]);
  });

  test("keeps the license and readme, and what they mention stays out", () {
    for (final kind in SkinKind.values) {
      final project = _project(kind, {
        if (kind == SkinKind.modern) "skin.xml": "<WasabiXML/>",
        "README.md": "see mockup.png",
        "read me.txt": "",
        "LICENSE": "",
        "fonts/Pixel-LICENSE.txt": "",
        "OFL.txt": "",
        "mockup.png": "",
        "readmefirst.png": "",
      });
      expect(project.unusedFiles(), ["mockup.png", "readmefirst.png"]);
    }
  });

  test("an export keeps everything unless asked", () {
    final project = _project(SkinKind.classic, {"mockup.png": ""});
    expect(
      ZipDecoder().decodeBytes(project.exportArchive()).files,
      hasLength(1),
    );
  });
}
