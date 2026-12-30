import "dart:io";
import "dart:ui" as ui;

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

/// A [width] by [height] PNG with its left half white, the rest see-through.
Future<List<int>> picture(int width, int height) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    ui.Rect.fromLTWH(0, 0, width / 2, height.toDouble()),
    ui.Paint()..color = const ui.Color(0xFFFFFFFF),
  );
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

void main() {
  testWidgets("a window's shape stretches with its background", (tester) async {
    final dir = Directory.systemTemp.createTempSync("region_stretched");
    addTearDown(() => dir.deleteSync(recursive: true));
    final layout = await tester.runAsync(() async {
      File("${dir.path}/bg.png").writeAsBytesSync(await picture(4, 2));
      File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<elements><bitmap id="bg" file="bg.png"/></elements>
<container id="main"><layout id="normal" background="bg" w="12" h="8"/></container>
</WasabiXML>''');
      final skin = await WasabiSkinData.load(Directory(dir.path));
      return skin.container("main")!.layout("normal")!;
    });

    ui.Rect bounds() => ui.Rect.fromPoints(
      layout!.region!.first[0],
      layout.region!.first[2],
    );
    expect(bounds(), const ui.Rect.fromLTWH(0, 0, 6, 8));
    layout!.root.attributes["w"] = "20";
    expect(bounds(), const ui.Rect.fromLTWH(0, 0, 10, 8));
    expect(layout.region, same(layout.region));
  });
}
