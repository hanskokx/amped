import "dart:convert";
import "dart:typed_data";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:test/test.dart";

/// A `.bmp` header alone, which is all a size check reads.
Uint8List _bmp(int width, int height) {
  final bytes = ByteData(54)
    ..setUint8(0, 0x42)
    ..setUint8(1, 0x4D)
    ..setUint32(14, 40, Endian.little)
    ..setInt32(18, width, Endian.little)
    ..setInt32(22, height, Endian.little);
  return bytes.buffer.asUint8List();
}

Uint8List _png(int width, int height) {
  final bytes = ByteData(33)
    ..setUint32(0, 0x89504E47)
    ..setUint32(4, 0x0D0A1A0A)
    ..setUint32(8, 13)
    ..setUint32(12, 0x49484452)
    ..setUint32(16, width)
    ..setUint32(20, height);
  return bytes.buffer.asUint8List();
}

List<SkinIssueCode> _codes(SkinProject project) => [
  for (final issue in project.validate()) issue.code,
];

const _script = """
#include <lib/std.mi>
System.onScriptLoaded() {}
""";

SkinProject _modern({String script = _script, bool compiled = true}) {
  final project = SkinProject.blank(SkinKind.modern, "Mine")
    ..files.writeText("scripts/a.m", script);
  if (compiled) project.files.write("scripts/a.maki", [1]);
  return project;
}

void main() {
  group("image sizes", () {
    test("are read from a bmp, a top-down bmp, a png, a gif and a jpeg", () {
      expect(imageSizeOf(_bmp(68, 433)), (68, 433));
      expect(imageSizeOf(_bmp(68, -433)), (68, 433));
      expect(imageSizeOf(_png(275, 116)), (275, 116));
      expect(
        imageSizeOf(
          Uint8List.fromList([...ascii.encode("GIF89a"), 9, 1, 18, 0]),
        ),
        (265, 18),
      );
      expect(
        imageSizeOf(
          Uint8List.fromList([
            0xFF, 0xD8, // start
            0xFF, 0xE0, 0, 4, 0, 0, // an app segment
            0xFF, 0xC0, 0, 17, 8, 0, 116, 1, 19, 3, // frame
          ]),
        ),
        (275, 116),
      );
    });

    test("are unknown for bytes that are no image", () {
      expect(imageSizeOf(Uint8List.fromList(utf8.encode("hello"))), isNull);
      expect(imageSizeOf(Uint8List(0)), isNull);
      expect(imageSizeOf(Uint8List.fromList([0xFF, 0xD8, 0xFF])), isNull);
    });
  });

  group("classic sheets", () {
    SkinProject classic(String name, Uint8List bytes) =>
        SkinProject(kind: SkinKind.classic, name: "Mine")
          ..files.write(name, bytes);

    test("too small for the player is an error naming both sizes", () {
      final issue = classic("MAIN.BMP", _bmp(200, 116)).validate().single;
      expect(issue.code, SkinIssueCode.sheetTooSmall);
      expect(issue.severity, SkinIssueSeverity.error);
      expect(issue.path, "MAIN.BMP");
      expect(issue.subject, "275x116");
      expect(issue.found, "200x116");
    });

    test("short of the usual size but readable is a warning", () {
      final issue = classic("volume.bmp", _bmp(68, 421)).validate().single;
      expect(issue.code, SkinIssueCode.sheetIncomplete);
      expect(issue.severity, SkinIssueSeverity.warning);
      expect(issue.subject, "68x433");
    });

    test("of the usual size or larger is fine", () {
      expect(classic("main.png", _png(300, 200)).validate(), isEmpty);
    });

    test("that cannot be read is an error", () {
      final issue = classic("text.bmp", Uint8List(3)).validate().single;
      expect(issue.code, SkinIssueCode.unreadableImage);
      expect(issue.severity, SkinIssueSeverity.error);
    });

    test("only the file the player takes is checked", () {
      final project = classic("main.bmp", _bmp(275, 116))
        ..files.write("main.png", _png(1, 1));
      expect(project.validate(), isEmpty);
    });
  });

  group("the name", () {
    test("is required of a classic skin", () {
      final project = SkinProject.blank(SkinKind.classic, "  ");
      final issue = project.validate().single;
      expect(issue.code, SkinIssueCode.missingName);
      expect(issue.severity, SkinIssueSeverity.error);
      expect(issue.path, "");
    });

    test("is required in a modern skin's skin.xml", () {
      final project = SkinProject.blank(SkinKind.modern, "");
      final issue = project.validate().single;
      expect(issue.code, SkinIssueCode.missingName);
      expect(issue.path, "skin.xml");
    });
  });

  test("a file named only in a comment is not missed", () {
    final project = SkinProject.blank(SkinKind.modern, "Mine")
      ..files.writeText(
        "extra.xml",
        '<!-- <bitmap file="gone.png"/>\n -->\n<bitmap file="lost.png"/>',
      );
    final issue = project.validate().single;
    expect(issue.subject, "lost.png");
    expect(issue.line, 3);
  });

  group("scripts", () {
    test("that compile and are built are fine", () {
      expect(_modern().validate(), isEmpty);
    });

    test("that do not compile are errors with their place", () {
      final project = _modern(
        script: "#include <lib/std.mi>\nSystem.onScriptLoaded() { nope(); }\n",
      );
      final issue = project.validate().first;
      expect(issue.code, SkinIssueCode.scriptError);
      expect(issue.severity, SkinIssueSeverity.error);
      expect(issue.path, "scripts/a.m");
      expect(issue.line, 2);
      expect(issue.column, isNotNull);
      expect(issue.subject, isNotEmpty);
    });

    test("newer than their binary are errors", () {
      final project = _modern()..files.writeText("scripts/a.m", "$_script\n");
      final issue = project.validate().single;
      expect(issue.code, SkinIssueCode.scriptOutOfDate);
      expect(issue.severity, SkinIssueSeverity.error);
      expect(issue.path, "scripts/a.m");
    });

    test("are stale when a file they include is newer", () {
      final project = SkinProject.blank(SkinKind.modern, "Mine")
        ..files.writeText("scripts/b.mi", "Global Int x;\n")
        ..files.writeText(
          "scripts/a.m",
          '#include <lib/std.mi>\n#include "b.mi"\n'
              "System.onScriptLoaded() { x = 1; }\n",
        )
        ..files.write("scripts/a.maki", [1]);
      expect(project.validate(), isEmpty);
      project.files.writeText("scripts/b.mi", "Global Int x; // later\n");
      expect(_codes(project), [SkinIssueCode.scriptOutOfDate]);
    });

    test("do not include a file that only other scripts include", () {
      final project = SkinProject.blank(SkinKind.modern, "Mine")
        ..files.writeText(
          "scripts/part.m",
          "#ifndef included\n#error include only\n#endif\n",
        )
        ..files.writeText(
          "scripts/a.m",
          '#include <lib/std.mi>\n#include "part.m"\n'
              "System.onScriptLoaded() {}\n",
        )
        ..files.write("scripts/a.maki", [1]);
      expect(project.scripts, ["scripts/a.m"]);
      expect(project.validate(), isEmpty);
    });

    test("stay stale through an archive", () {
      final project = _modern()..files.writeText("scripts/a.m", "$_script\n");
      final again = SkinProject.openArchive(project.exportArchive());
      expect(
        _codes((again as SkinOpened).project),
        [SkinIssueCode.scriptOutOfDate],
      );
    });
  });

  group("file times", () {
    test("move forward with each write and stay with a copy or rename", () {
      final files = SkinFiles()
        ..writeText("a", "1")
        ..writeText("b", "1");
      expect(files.modified("b")!.isAfter(files.modified("a")!), isTrue);
      final a = files.modified("a");
      expect(files.copy().modified("a"), a);
      files.rename("a", "c");
      expect(files.modified("c"), a);
      expect(files.modified("a"), isNull);
    });
  });
}
