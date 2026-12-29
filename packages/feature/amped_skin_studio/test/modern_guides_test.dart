import "dart:io";
import "dart:ui" as ui;

import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/src/reference/reference_library.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

// The guides to a modern skin build one small skin, a file at a time: each
// `xml` block that begins with a comment naming a file is part of that file.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Map<String, String> guideFiles() {
    final blocks = RegExp(r"```xml\n<!-- (\S+) -->\n(.*?)```", dotAll: true);
    final files = <String, String>{};
    for (final id in modernGuideIds) {
      final markdown = File("assets/guides/en/$id.md").readAsStringSync();
      for (final match in blocks.allMatches(markdown)) {
        files.update(
          match[1]!,
          (text) => "$text${match[2]}",
          ifAbsent: () => match[2]!,
        );
      }
    }
    return files;
  }

  Future<List<int>> png(int width, int height) async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
        .drawPaint(ui.Paint()..color = const ui.Color(0xFF808080));
    final image = await recorder.endRecording().toImage(width, height);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  }

  test("the guides' skin loads, with everything it names", () async {
    final files = guideFiles();
    expect(files.keys, {
      "skin.xml",
      "xml/elements.xml",
      "xml/controls.xml",
      "xml/player.xml",
    });
    final root = Directory.systemTemp.createTempSync("guide_skin");
    addTearDown(() => root.deleteSync(recursive: true));
    for (final MapEntry(:key, :value) in files.entries) {
      File("${root.path}/$key")
        ..createSync(recursive: true)
        ..writeAsStringSync(value);
    }
    final named = RegExp('file="([^"]+\\.png)"');
    for (final text in files.values) {
      for (final match in named.allMatches(text)) {
        File("${root.path}/${match[1]}")
          ..createSync(recursive: true)
          ..writeAsBytesSync(await png(64, 64));
      }
    }

    final skin = await WasabiSkinData.load(Directory(root.path));

    final layout = skin.container("main")!.layout("normal")!;
    expect(layout.size, const ui.Size(240, 90));
    for (final text in files.values) {
      for (final match in RegExp('<bitmap id="([^"]+)"').allMatches(text)) {
        expect(skin.bitmap(match[1]), isNotNull, reason: match[1]);
      }
    }
    final group = layout.root.children.singleWhere((c) => c.tag == "group");
    expect(group.children.map((c) => c.id), [
      "title",
      "time",
      "seek",
      "play",
      "stop",
    ]);
    expect(skin.color("player.text"), const ui.Color(0xFF00FFA0));
  });

  test("the guides name only elements and attributes the player reads", () {
    // `skininfo`'s fields are text for people, and `version` heads the file.
    const extra = {"name", "author", "version"};
    final blocks = RegExp(r"```xml\n(.*?)```", dotAll: true);
    for (final id in modernGuideIds) {
      final markdown = File("assets/guides/en/$id.md").readAsStringSync();
      for (final block in blocks.allMatches(markdown)) {
        final xml = block[1]!.replaceAll(RegExp("<!--.*?-->"), "");
        for (final tag in RegExp(r"<([A-Za-z]+)").allMatches(xml)) {
          final name = tag[1]!.toLowerCase();
          if (extra.contains(name)) continue;
          expect(skinXmlElements, contains(name), reason: id);
        }
        for (final attribute in RegExp(r'\s([A-Za-z_]+)="').allMatches(xml)) {
          final name = attribute[1]!.toLowerCase();
          if (extra.contains(name)) continue;
          expect(skinXmlAttributes, contains(name), reason: id);
        }
      }
    }
  });
}
