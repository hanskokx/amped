import "dart:io";
import "dart:ui" as ui;

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  testWidgets("a region layer with no picture cuts nothing", (tester) async {
    final dir = Directory.systemTemp.createTempSync("region_picture");
    addTearDown(() => dir.deleteSync(recursive: true));
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      // A transparent bottom row, so the window has a shape.
      ui.Canvas(recorder).drawRect(
        const ui.Rect.fromLTWH(0, 0, 20, 9),
        ui.Paint()..color = const ui.Color(0xFF808080),
      );
      final image = await recorder.endRecording().toImage(20, 10);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File("${dir.path}/art.png").writeAsBytesSync(data!.buffer.asUint8List());
    });
    File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<bitmap id="art" file="art.png"/>
<container id="main">
  <layout id="normal" background="art" w="20" h="10">
    <layer x="5" y="0" image="missing" sysregion="-2"/>
  </layout>
</container>
</WasabiXML>''');
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;

    final region = wasabiLayoutRegion(
      skin,
      skin.container("main")!.layout("normal")!,
    );

    // The shape still reaches the right edge.
    expect(
      region!.map((polygon) => polygon[2].dx).reduce((a, b) => a > b ? a : b),
      20,
    );
  });
}
