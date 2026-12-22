import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_project/amped_skin_project_io.dart";
import "package:archive/archive.dart";
import "package:test/test.dart";

Uint8List _zip(Map<String, String> files) {
  final archive = Archive();
  for (final e in files.entries) {
    archive.add(ArchiveFile.bytes(e.key, utf8.encode(e.value)));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

SkinProject _open(Uint8List bytes, {String? name}) =>
    (SkinProject.openArchive(bytes, fallbackName: name) as SkinOpened).project;

void main() {
  group("SkinFiles", () {
    test("paths are cleaned and matched without regard to case", () {
      final files = SkinFiles();
      files.writeText(r"XML\.\Player.xml", "a");
      expect(files.paths, ["XML/Player.xml"]);
      expect(files.readText("xml/player.XML"), "a");
      expect(files.exists("Xml/../xml/PLAYER.xml"), isTrue);
      expect(files.resolve("xml/player.xml"), "XML/Player.xml");
    });

    test("a path that leaves the root is refused", () {
      final files = SkinFiles();
      expect(() => files.write("../x", [1]), throwsArgumentError);
      expect(() => files.write("", [1]), throwsArgumentError);
      expect(SkinFiles.normalize("a/../../b"), isNull);
    });

    test("writing over a file keeps its name and says it changed", () {
      final files = SkinFiles();
      final seen = <String>[];
      files.changes.listen((c) => seen.add("$c"));
      files.write("Main.bmp", [1]);
      files.write("main.bmp", [2]);
      files.remove("MAIN.BMP");
      expect(seen, [
        "SkinFileChangeKind.added Main.bmp",
        "SkinFileChangeKind.changed Main.bmp",
        "SkinFileChangeKind.removed Main.bmp",
      ]);
      expect(files.revision, 3);
      expect(files.remove("main.bmp"), isFalse);
    });

    test("rename moves a file and refuses to overwrite another", () {
      final files = SkinFiles({
        "a.txt": [1],
        "b.txt": [2],
      });
      expect(files.rename("a.txt", "c/d.txt"), isTrue);
      expect(files.paths, ["b.txt", "c/d.txt"]);
      expect(files.rename("b.txt", "C/D.txt"), isFalse);
      expect(files.rename("none", "x"), isFalse);
      expect(files.rename("b.txt", "B.TXT"), isTrue);
    });

    test("list gives the files and folders of one folder", () {
      final files = SkinFiles({
        "skin.xml": [1],
        "xml/a.xml": [1],
        "xml/deep/b.xml": [1],
        "scripts/x.m": [1],
      });
      final root = files.list();
      expect(root.files, ["skin.xml"]);
      expect(root.folders, ["scripts", "xml"]);
      final xml = files.list("XML");
      expect(xml.files, ["xml/a.xml"]);
      expect(xml.folders, ["deep"]);
    });

    test("copy is independent", () {
      final files = SkinFiles({
        "a": [1],
      });
      final copy = files.copy()..write("a", [2]);
      expect(files.read("a"), [1]);
      expect(copy.read("a"), [2]);
    });

    test("text falls back to Latin-1", () {
      final files = SkinFiles({
        "a.txt": [0x63, 0x61, 0x66, 0xE9],
      });
      expect(files.readText("a.txt"), "café");
    });
  });

  group("opening", () {
    test("an archive with a skin.xml is modern, whatever folder it is in", () {
      final project = _open(
        _zip({
          "Mine/skin.xml":
              "<WasabiXML><skininfo><name>Night</name></skininfo></WasabiXML>",
          "Mine/xml/player.xml": "<x/>",
          "other.txt": "outside",
        }),
        name: "mine.wal",
      );
      expect(project.kind, SkinKind.modern);
      expect(project.name, "Night");
      expect(project.files.paths, ["skin.xml", "xml/player.xml"]);
    });

    test("an archive without one is classic, named from its file", () {
      final project = _open(
        _zip({"Main.bmp": "x", "pledit.txt": "y"}),
        name: "C:\\skins\\Green.wsz",
      );
      expect(project.kind, SkinKind.classic);
      expect(project.name, "Green");
      expect(project.archiveSuffix, ".wsz");
    });

    test("a nameless skin is Untitled", () {
      expect(_open(_zip({"Main.bmp": "x"})).name, "Untitled");
    });

    test("not an archive, and an empty one", () {
      expect(
        (SkinProject.openArchive(
                  Uint8List.fromList([1, 2, 3]),
                )
                as SkinOpenFailed)
            .problem,
        SkinOpenProblem.notAnArchive,
      );
      expect(
        (SkinProject.openArchive(
                  Uint8List.fromList(ZipEncoder().encode(Archive())),
                )
                as SkinOpenFailed)
            .problem,
        SkinOpenProblem.empty,
      );
    });

    test("entries that climb out of the root are left out", () {
      final project = _open(_zip({"a.bmp": "x", "../evil.bmp": "y"}));
      expect(project.files.paths, ["a.bmp"]);
    });

    test("a blank modern skin has its skin.xml, escaped, and validates", () {
      final project = SkinProject.blank(SkinKind.modern, "A & B <1>");
      expect(
        project.files.readText("skin.xml"),
        contains("A &amp; B &lt;1&gt;"),
      );
      expect(project.validate(), isEmpty);
    });
  });

  group("exporting", () {
    test("the same project gives the same bytes, and opens again", () {
      final project = SkinProject.blank(SkinKind.modern, "Round")
        ..files.writeText("scripts/a.m", "// source")
        ..files.write("scripts/a.maki", [1, 2, 3]);
      final first = project.exportArchive();
      expect(project.exportArchive(), first);
      final again = _open(first);
      expect(again.kind, SkinKind.modern);
      expect(again.name, "Round");
      expect(again.files.paths, project.files.paths);
      expect(again.files.read("scripts/a.maki"), [1, 2, 3]);
    });

    test("sources can be left out of the archive", () {
      final project = SkinProject.blank(SkinKind.modern, "S")
        ..files.writeText("scripts/a.m", "// source")
        ..files.write("scripts/a.maki", [1]);
      final slim = _open(project.exportArchive(includeScriptSources: false));
      expect(slim.files.paths, ["scripts/a.maki", "skin.xml"]);
    });

    test("a classic skin round trips file for file", () {
      final project = SkinProject(kind: SkinKind.classic, name: "C")
        ..files.write("Main.bmp", [1, 2])
        ..files.write("cursors/normal.cur", [3]);
      final again = _open(project.exportArchive(), name: "C.wsz");
      expect(again.kind, SkinKind.classic);
      expect(again.files.paths, ["cursors/normal.cur", "Main.bmp"]);
      expect(again.files.read("Main.bmp"), [1, 2]);
    });
  });

  group("validating a modern skin", () {
    SkinProject modern(Map<String, String> files) {
      final project = SkinProject.blank(SkinKind.modern, "M");
      files.forEach(project.files.writeText);
      return project;
    }

    test("no skin.xml is an error", () {
      final project = SkinProject(kind: SkinKind.modern, name: "x");
      expect(project.validate().map((i) => i.code), [SkinIssueCode.noSkinXml]);
    });

    test("a reference is found beside its XML or from the root", () {
      final project = modern({
        "xml/player.xml":
            '<elements><bitmap id="a" file="img/a.png"/>\n'
            '<bitmap id="b" file="b.png"/><script file="scripts/x.maki"/></elements>',
        "xml/img/a.png": "x",
        "b.png": "x",
        "scripts/x.maki": "x",
      });
      expect(project.validate(), isEmpty);
    });

    test(
      "a missing file is an error with its place; a missing font a warning",
      () {
        final project = modern({
          "xml/player.xml":
              '<elements>\n<bitmap id="a" file="gone.png"/>\n'
              '<truetypefont file="arial.ttf"/></elements>',
        });
        final issues = project.validate();
        expect(issues.map((i) => (i.severity, i.line, i.subject)), [
          (SkinIssueSeverity.error, 2, "gone.png"),
          (SkinIssueSeverity.warning, 3, "arial.ttf"),
        ]);
        expect(issues.first.path, "xml/player.xml");
      },
    );

    test("urls, paths with a variable and wildcards are not looked for", () {
      final project = modern({
        "xml/a.xml":
            '<include file="http://x/y.xml"/> <include file="@PATH@/a.xml"/> '
            '<include file="%x%.xml"/> <include file="*.xml"/>',
      });
      expect(project.validate(), isEmpty);
    });

    test("a script without its compiled file is a warning", () {
      final project = modern({"scripts/a.m": "//"});
      final issue = project.validate().single;
      expect(issue.code, SkinIssueCode.scriptNotCompiled);
      expect(issue.subject, "scripts/a.maki");
    });
  });

  group("validating a classic skin", () {
    test("an unknown bitmap is a warning and a known one is not", () {
      final project = SkinProject(kind: SkinKind.classic, name: "c")
        ..files.write("MAIN.BMP", [1])
        ..files.write("extra.bmp", [1])
        ..files.write("readme.txt", [1])
        ..files.write("sub/other.bmp", [1]);
      expect(
        project
            .validate()
            .where((i) => i.code == SkinIssueCode.unrecognizedFile)
            .map((i) => i.path),
        ["extra.bmp"],
      );
    });

    test("an empty skin is a warning", () {
      final project = SkinProject(kind: SkinKind.classic, name: "c");
      expect(project.validate().single.code, SkinIssueCode.emptySkin);
    });
  });

  group("the skins the app carries", () {
    for (final (path, kind) in [
      (
        "../amped_classic_skin/assets/skins/Amped-Classic.wsz",
        SkinKind.classic,
      ),
      ("../amped_wasabi/assets/skins/Amped-Modern.wal", SkinKind.modern),
    ]) {
      test("$path opens, validates and packs again with the same files", () {
        final bytes = File(path).readAsBytesSync();
        final project = _open(bytes, name: path.split("/").last);
        expect(project.kind, kind);
        // The bundled modern skin's playlist script includes a file it does
        // not carry, so it does not compile.
        expect(
          [
            for (final issue in project.validate())
              if (issue.severity == SkinIssueSeverity.error)
                "${issue.path} ${issue.subject}",
          ],
          kind == SkinKind.modern
              ? ["scripts/init_Playlist.m cannot find include gen_pageguids.m"]
              : isEmpty,
        );
        final again = _open(project.exportArchive());
        expect(again.kind, kind);
        expect(again.files.paths, project.files.paths);
        for (final p in project.files.paths) {
          expect(again.files.read(p), project.files.read(p), reason: p);
        }
      });
    }
  });

  group("folders", () {
    test("a project written to a folder and read back is the same", () {
      final dir = Directory.systemTemp.createTempSync("skin_project");
      addTearDown(() => dir.deleteSync(recursive: true));
      final project = SkinProject.blank(SkinKind.modern, "Disk")
        ..files.write("xml/a.xml", [1])
        ..files.write("img/b.png", [2, 3]);
      writeSkinFolder(project, dir);
      final read = readSkinFolder(dir);
      expect(read.kind, SkinKind.modern);
      expect(read.name, "Disk");
      expect(read.files.paths, project.files.paths);
      expect(read.files.read("img/b.png"), [2, 3]);
    });

    test("a folder with no skin.xml is classic and named for itself", () {
      final dir = Directory.systemTemp
          .createTempSync("skin_project")
          .createTempSync("Green");
      addTearDown(() => dir.parent.deleteSync(recursive: true));
      File("${dir.path}/main.bmp").writeAsBytesSync([1]);
      final read = readSkinFolder(dir);
      expect(read.kind, SkinKind.classic);
      expect(read.name, startsWith("Green"));
    });
  });
}
