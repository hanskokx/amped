import "dart:convert";
import "dart:io";
import "dart:ui" as ui;

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

/// A white 12 by 12 JPEG, which can't have see-through pixels.
const _jpeg =
    "/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAA0JCgsKCA0LCgsODg0PEyAVExISEyccHhcg"
    "LikxMC4pLSwzOko+MzZGNywtQFdBRkxOUlNSMj5aYVpQYEpRUk//2wBDAQ4ODhMREyYV"
    "FSZPNS01T09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09P"
    "T09PT0//wAARCAAMAAwDASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQF"
    "BgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEI"
    "I0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNk"
    "ZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLD"
    "xMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEB"
    "AQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJB"
    "UQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZH"
    "SElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaan"
    "qKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oA"
    "DAMBAAIRAxEAPwD06iiigD//2Q==";

/// A 20 by 20 PNG whose right half is white but for a hole in its middle.
Future<List<int>> _outline() async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    ..drawRect(
      const ui.Rect.fromLTWH(10, 0, 10, 20),
      ui.Paint()..color = const ui.Color(0xFFFFFFFF),
    )
    ..drawRect(
      const ui.Rect.fromLTWH(13, 8, 4, 4),
      ui.Paint()..blendMode = ui.BlendMode.clear,
    );
  final image = await recorder.endRecording().toImage(20, 20);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

void main() {
  testWidgets("a see-through window cuts opaque pictures to its outline", (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync("art_cut");
    addTearDown(() => dir.deleteSync(recursive: true));
    final skin = (await tester.runAsync(() async {
      File("${dir.path}/bg.png").writeAsBytesSync(await _outline());
      File("${dir.path}/art.jpg").writeAsBytesSync(base64Decode(_jpeg));
      File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<elements>
  <bitmap id="bg" file="bg.png"/>
  <bitmap id="art" file="art.jpg"/>
</elements>
<container id="main">
  <layout id="normal" background="bg" desktopalpha="1">
    <layer id="art" image="art" x="4" y="4" ghost="1"/>
    <layer id="button" image="art" x="4" y="4"/>
    <layer id="clear" image="bg" x="4" y="4" ghost="1"/>
  </layout>
  <layout id="shaped" background="bg">
    <layer id="art" image="art" x="4" y="4" ghost="1"/>
  </layout>
</container>
</WasabiXML>''');
      return WasabiSkinData.load(Directory(dir.path));
    }))!;

    List<List<ui.Offset>>? cut(String layoutId, String id) {
      final layout = skin.container("main")!.layout(layoutId)!;
      final object = layout.root.children.firstWhere((c) => c.id == id);
      return wasabiArtCut(skin, layout, object);
    }

    final path = ui.Path();
    for (final polygon in cut("normal", "art")!) {
      path.addPolygon(polygon, true);
    }
    // In the picture's own pixels: the outline starts 6 in, and the hole
    // inside it is filled.
    expect(path.contains(const ui.Offset(2, 1)), isFalse);
    expect(path.contains(const ui.Offset(7, 1)), isTrue);
    expect(path.contains(const ui.Offset(11, 6)), isTrue);
    // What takes the mouse, pictures with their own see-through pixels and
    // windows already cut to their shape are left as they are.
    expect(cut("normal", "button"), isNull);
    expect(cut("normal", "clear"), isNull);
    expect(cut("shaped", "art"), isNull);
  });
}
