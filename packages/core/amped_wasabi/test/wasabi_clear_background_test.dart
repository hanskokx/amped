import "dart:io";
import "dart:ui" as ui;

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  testWidgets("a see-through background does not clip the window away", (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync("clear_background");
    addTearDown(() => dir.deleteSync(recursive: true));
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder);
      final image = await recorder.endRecording().toImage(20, 20);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File(
        "${dir.path}/clear.png",
      ).writeAsBytesSync(data!.buffer.asUint8List());
    });
    File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<bitmap id="clear" file="clear.png"/>
<container id="main">
  <layout id="normal" background="clear" alphabackground="clear">
    <rect x="0" y="0" w="20" h="20" color="255,0,0" filled="1"/>
  </layout>
</container>
</WasabiXML>''');
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;

    final layout = skin.container("main")!.layout("normal")!;
    expect(wasabiLayoutRegion(skin, layout), isNull);
  });
}
