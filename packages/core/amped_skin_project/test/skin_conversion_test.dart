import "dart:io";
import "dart:typed_data";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:test/test.dart";

SkinProject _bundled(String path) {
  final bytes = File(path).readAsBytesSync();
  return (SkinProject.openArchive(bytes) as SkinOpened).project;
}

SkinProject _classic() =>
    _bundled("../amped_classic_skin/assets/skins/Amped-Classic.wsz");

SkinProject _modern() =>
    _bundled("../amped_wasabi/assets/skins/Amped-Modern.wal");

SkinProject _converted() => (_classic().toModern() as ConversionDone).project;

Set<ConversionBlockerCode> _codes(ConversionResult result) => {
  for (final b in (result as ConversionRefused).blockers) b.code,
};

void main() {
  _handMade();
  _smallThings();
  group("sprite tables", () {
    test("ids are unique, sheets known, rectangles positive", () {
      final ids = <String>{};
      for (final sprite in classicSprites) {
        expect(ids.add(sprite.id), isTrue, reason: sprite.id);
        expect(classicSpriteSheets, contains(sprite.sheet));
        expect(sprite.id, startsWith("${sprite.sheet}."));
        expect(sprite.x >= 0 && sprite.y >= 0, isTrue, reason: sprite.id);
        expect(sprite.w > 0 && sprite.h > 0, isTrue, reason: sprite.id);
      }
      for (final sheet in classicSpriteSheets) {
        expect(classicSpritesOf(sheet), isNotEmpty, reason: sheet);
        expect(SkinProject.classicBitmaps, contains(sheet));
      }
    });

    test("every layout element names tabled sprites", () {
      for (final window in ClassicWindow.values) {
        final ids = <String>{};
        for (final element in window.elements) {
          expect(ids.add(element.id.toLowerCase()), isTrue, reason: element.id);
          for (final id in element.sprites) {
            expect(classicSprite(id), isNotNull, reason: id);
          }
        }
      }
    });
  });

  group("classic to modern", () {
    test("the equalizer has its preamp and ten band sliders", () {
      final done = _classic().toModern() as ConversionDone;
      final eq = done.project.files.readText("xml/eq.xml")!;
      expect(eq, contains('id="Preamp"'));
      expect(eq, contains('action="EQ_PREAMP" orientation="v"'));
      expect(eq, contains('id="Band.10"'));
      expect(eq, contains('action="EQ_BAND" param="10" orientation="v"'));
    });

    test("the bundled skin becomes a valid modern skin with no script", () {
      final source = _classic();
      final result = source.toModern();
      expect(result, isA<ConversionDone>());
      final done = result as ConversionDone;
      final project = done.project;
      expect(project.kind, SkinKind.modern);
      expect(project.name, source.name);
      expect(
        project.validate().where((i) => i.severity == SkinIssueSeverity.error),
        isEmpty,
      );
      expect(
        project.files.paths.where(
          (p) => p.endsWith(".m") || p.endsWith(".maki"),
        ),
        isEmpty,
      );
      final skinXml = project.files.readText("skin.xml")!;
      expect(skinXml, contains("<name>${source.name}</name>"));
      expect(skinXml, contains('<include file="xml/main.xml"/>'));
      final main = project.files.readText("xml/main.xml")!;
      expect(main, contains('<container id="main">'));
      expect(main, contains('<layout id="normal" w="275" h="116">'));
      expect(main, contains('action="PLAY"'));
      expect(main, contains('downImage="classic.cbuttons.play.pressed"'));
      expect(
        project.files.readText("xml/bitmaps.xml"),
        contains('<bitmap id="classic.cbuttons.play"'),
      );
    });

    test("every file is kept and the report says what was made", () {
      final source = _classic();
      final done = source.toModern() as ConversionDone;
      for (final path in source.files.paths) {
        expect(
          done.project.files.read("classic/$path"),
          source.files.read(path),
          reason: path,
        );
      }
      expect(done.report.kept, hasLength(source.files.length));
      expect(done.report.dropped, isEmpty);
      final generated = done.report.generated.map((e) => e.subject);
      expect(
        generated,
        containsAll([
          ConversionSubject.skinXml,
          ConversionSubject.bitmapDefinitions,
          ConversionSubject.window,
        ]),
      );
    });

    test("a window whose bitmap is missing is left out", () {
      final project = SkinProject(kind: SkinKind.classic, name: "Bare");
      project.files.write("main.bmp", [1, 2, 3]);
      final done = project.toModern() as ConversionDone;
      expect(done.project.files.exists("xml/eq.xml"), isFalse);
      expect(done.project.files.exists("xml/pledit.xml"), isFalse);
      expect(done.project.files.exists("xml/pl.xml"), isFalse);
      final main = done.project.files.readText("xml/main.xml")!;
      expect(main, contains('id="Background"'));
      expect(main, isNot(contains('id="Play"')));
      // And it still comes back.
      expect(done.project.classicEligibility(), isA<ClassicEligible>());
    });

    test("a modern project is refused", () {
      expect(_codes(_modern().toModern()), {ConversionBlockerCode.wrongKind});
    });
  });

  group("modern to classic", () {
    test("the bundled modern skin is refused, with reasons", () {
      final eligibility = _modern().classicEligibility();
      expect(eligibility, isA<ClassicIneligible>());
      final codes = {
        for (final b in (eligibility as ClassicIneligible).blockers) b.code,
      };
      expect(codes, contains(ConversionBlockerCode.scriptsPresent));
      expect(codes, contains(ConversionBlockerCode.unsupportedElement));
      expect(codes, contains(ConversionBlockerCode.unknownBitmap));
      expect(_modern().toClassic(), isA<ConversionRefused>());
    });

    test("a classic project is refused", () {
      expect(_codes(_classic().toClassic()), {ConversionBlockerCode.wrongKind});
    });

    test("classic to modern to classic gives the same bitmaps", () {
      final source = _classic();
      final modern = _converted();
      expect(modern.classicEligibility(), isA<ClassicEligible>());
      final done = modern.toClassic() as ConversionDone;
      expect(done.project.kind, SkinKind.classic);
      expect(done.project.files.paths, source.files.paths);
      for (final path in source.files.paths) {
        expect(
          done.project.files.read(path),
          source.files.read(path),
          reason: path,
        );
      }
      expect(done.report.dropped.map((e) => e.path), contains("skin.xml"));
      expect(done.project.validate(), isEmpty);
    });

    test("the exported archive opens as a modern skin again", () {
      final bytes = _converted().exportArchive();
      final opened = (SkinProject.openArchive(bytes) as SkinOpened).project;
      expect(opened.kind, SkinKind.modern);
      expect(opened.classicEligibility(), isA<ClassicEligible>());
    });
  });

  group("eligibility blockers", () {
    SkinProject edited(
      void Function(SkinProject project) change,
    ) {
      final project = _converted();
      change(project);
      return project;
    }

    void replaceIn(SkinProject p, String path, String from, String to) {
      final text = p.files.readText(path)!;
      expect(text, contains(from));
      p.files.writeText(path, text.replaceFirst(from, to));
    }

    Set<ConversionBlockerCode> codesOf(SkinProject p) {
      final eligibility = p.classicEligibility();
      return eligibility is ClassicIneligible
          ? {for (final b in eligibility.blockers) b.code}
          : {};
    }

    test("a script", () {
      final p = edited((p) => p.files.writeText("scripts/a.maki", "x"));
      expect(codesOf(p), {ConversionBlockerCode.scriptsPresent});
    });

    test("a script element", () {
      final p = edited(
        (p) => replaceIn(
          p,
          "skin.xml",
          "</WasabiXML>",
          '<script file="a.maki"/></WasabiXML>',
        ),
      );
      expect(codesOf(p), contains(ConversionBlockerCode.scriptsPresent));
    });

    test("an element no classic window has", () {
      final p = edited(
        (p) => replaceIn(
          p,
          "xml/main.xml",
          "</layout>",
          '<text id="t" x="0" y="0"/></layout>',
        ),
      );
      expect(codesOf(p), {ConversionBlockerCode.unsupportedElement});
    });

    test("an extra window", () {
      final p = edited(
        (p) => p.files.writeText(
          "xml/extra.xml",
          '<container id="other"><layout id="normal" w="1" h="1"/></container>',
        )..toString(),
      );
      replaceIn(
        p,
        "skin.xml",
        "</WasabiXML>",
        '<include file="xml/extra.xml"/></WasabiXML>',
      );
      expect(codesOf(p), {ConversionBlockerCode.unknownWindow});
    });

    test("an extra layout", () {
      final p = edited(
        (p) => replaceIn(
          p,
          "xml/main.xml",
          "</container>",
          '<layout id="shade" w="275" h="14"/></container>',
        ),
      );
      expect(codesOf(p), {ConversionBlockerCode.extraLayout});
    });

    test("a window of another size", () {
      final p = edited(
        (p) =>
            replaceIn(p, "xml/main.xml", 'w="275" h="116"', 'w="300" h="116"'),
      );
      expect(codesOf(p), {ConversionBlockerCode.wrongWindowSize});
    });

    test("a missing main window", () {
      final p = edited((p) {
        replaceIn(p, "skin.xml", '<include file="xml/main.xml"/>', "");
      });
      expect(codesOf(p), {ConversionBlockerCode.missingMainWindow});
    });

    test("a bitmap that is no classic sprite", () {
      final p = edited(
        (p) => replaceIn(
          p,
          "xml/bitmaps.xml",
          'id="classic.cbuttons.play"',
          'id="my.play"',
        ),
      );
      expect(
        codesOf(p),
        containsAll([
          ConversionBlockerCode.unknownBitmap,
          ConversionBlockerCode.unexpectedElement,
        ]),
      );
    });

    test("a sprite at another place", () {
      final p = edited(
        (p) => replaceIn(
          p,
          "xml/bitmaps.xml",
          'id="classic.cbuttons.play" file="classic/${_playFile(p)}" x="23"',
          'id="classic.cbuttons.play" file="classic/${_playFile(p)}" x="24"',
        ),
      );
      expect(codesOf(p), contains(ConversionBlockerCode.bitmapMismatch));
    });

    test("an element moved, changed or removed", () {
      var p = edited(
        (p) => replaceIn(p, "xml/main.xml", 'x="39" y="88"', 'x="40" y="88"'),
      );
      expect(codesOf(p), {ConversionBlockerCode.elementMismatch});
      p = edited(
        (p) => replaceIn(p, "xml/main.xml", 'action="PLAY"', 'action="STOP"'),
      );
      expect(codesOf(p), {ConversionBlockerCode.elementMismatch});
      p = edited(
        (p) =>
            replaceIn(p, "xml/main.xml", 'id="Play"', 'id="Play" alpha="100"'),
      );
      expect(codesOf(p), {ConversionBlockerCode.elementMismatch});
      p = edited(
        (p) => replaceIn(
          p,
          "xml/main.xml",
          RegExp(r'<button id="Play"[^>]*/>').firstMatch(
            p.files.readText("xml/main.xml")!,
          )![0]!,
          "",
        ),
      );
      expect(codesOf(p), {ConversionBlockerCode.missingElement});
    });

    test("an include that is not there", () {
      final p = edited((p) => p.files.remove("xml/eq.xml"));
      expect(codesOf(p), contains(ConversionBlockerCode.missingFile));
    });

    test("a modern skin with no skin.xml", () {
      final p = SkinProject(kind: SkinKind.modern, name: "x");
      expect(codesOf(p), {ConversionBlockerCode.noSkinXml});
    });

    test("two files for one bitmap", () {
      final p = edited((p) {
        final text = p.files.readText("xml/bitmaps.xml")!;
        p.files.write("classic/extra/cbuttons.png", Uint8List.fromList([1]));
        final file = _fileOf(p, "cbuttons");
        p.files.writeText(
          "xml/bitmaps.xml",
          text.replaceFirst(
            'id="classic.cbuttons.play" file="classic/$file"',
            'id="classic.cbuttons.play" file="classic/extra/cbuttons.png"',
          ),
        );
      });
      expect(codesOf(p), {ConversionBlockerCode.ambiguousSheet});
    });
  });
}

void _handMade() {
  group("a hand-made modern skin", () {
    SkinProject skin(String xml, {Map<String, List<int>> files = const {}}) {
      final p = SkinProject(kind: SkinKind.modern, name: "Hand");
      p.files.writeText("skin.xml", xml);
      for (final e in files.entries) {
        p.files.write(e.key, e.value);
      }
      return p;
    }

    const main =
        """<container id="main"><layout id="normal" w="275" h="116"><layer id="Background" x="0" y="0" image="classic.main.background"/></layout></container>""";

    test("its bitmaps may be anywhere and come back at the root", () {
      final p = skin(
        '<WasabiXML><bitmap id="classic.main.background" file="art/Main.PNG" '
        'x="0" y="0" w="275" h="116"/>$main</WasabiXML>',
        files: {
          "art/Main.PNG": [1, 2],
          "readme.txt": [3],
        },
      );
      expect(p.classicEligibility(), isA<ClassicEligible>());
      final done = p.toClassic() as ConversionDone;
      expect(done.project.files.read("Main.PNG"), [1, 2]);
      expect(done.project.files.exists("readme.txt"), isFalse);
      expect(
        done.report.dropped.map((e) => e.path),
        containsAll(["skin.xml", "readme.txt"]),
      );
    });

    test("a file in classic/ and a bitmap file of one name must agree", () {
      final p = skin(
        '<bitmap id="classic.main.background" file="art/main.png" '
        'x="0" y="0" w="275" h="116"/>$main',
        files: {
          "art/main.png": [1],
          "classic/main.png": [2],
        },
      );
      expect(p.classicEligibility(), isA<ClassicEligible>());
      final refused = p.toClassic() as ConversionRefused;
      expect(
        refused.blockers.single.code,
        ConversionBlockerCode.ambiguousSheet,
      );
    });

    test("the same bytes twice are one file", () {
      final p = skin(
        '<bitmap id="classic.main.background" file="art/main.png" '
        'x="0" y="0" w="275" h="116"/>$main',
        files: {
          "art/main.png": [1],
          "classic/main.png": [1],
        },
      );
      expect(p.toClassic(), isA<ConversionDone>());
    });

    test("misplaced and missing parts are named", () {
      Set<ConversionBlockerCode> codes(String xml) =>
          ((skin(xml).toClassic()) as ConversionRefused).blockers
              .map((b) => b.code)
              .toSet();
      expect(
        codes('<layout id="normal" w="1" h="1"/>$main'),
        contains(ConversionBlockerCode.unsupportedElement),
      );
      expect(
        codes('<layer id="x"/>$main'),
        contains(ConversionBlockerCode.unsupportedElement),
      );
      expect(
        codes(
          '<bitmap id="classic.main.background" file="nope.png" '
          'x="0" y="0" w="275" h="116"/>$main',
        ),
        contains(ConversionBlockerCode.missingFile),
      );
      expect(
        codes('<include file="skin.xml"/><include/>$main'),
        contains(ConversionBlockerCode.missingFile),
      );
      expect(
        codes('$main<container id="MAIN"><layout id="normal"/></container>'),
        contains(ConversionBlockerCode.duplicateWindow),
      );
    });
  });
}

void _smallThings() {
  test("values print for diagnostics and sheets are found", () {
    expect(classicSprite("cbuttons.play").toString(), contains("23,0"));
    expect(
      const ConversionBlocker(
        ConversionBlockerCode.missingFile,
        "a",
        subject: "b",
      ).toString(),
      contains("(b)"),
    );
    expect(
      const ConversionEntry(
        ConversionAction.kept,
        ConversionSubject.file,
        "a",
      ).toString(),
      contains("kept"),
    );
    final files = SkinFiles()..write("Main.JPG", [1]);
    expect(classicSheetPath(files, "main"), "Main.JPG");
    expect(classicSheetPath(files, "text"), isNull);
    expect(
      const SkinIssue(
        SkinIssueSeverity.error,
        SkinIssueCode.noSkinXml,
        "skin.xml",
        line: 2,
        subject: "x",
      ).toString(),
      contains("skin.xml:2 (x)"),
    );
  });
}

String _fileOf(SkinProject p, String stem) => p.files.paths
    .firstWhere((e) => e.toLowerCase().startsWith("classic/$stem."))
    .substring("classic/".length);

String _playFile(SkinProject p) => p.files.paths
    .firstWhere((e) => e.toLowerCase().startsWith("classic/cbuttons."))
    .substring("classic/".length);
