import "dart:io";
import "dart:ui" as ui;

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  testWidgets("a background with no visible pixel does not cut the window "
      "away", (tester) async {
    final dir = Directory.systemTemp.createTempSync("wasabi_blank_background");
    addTearDown(() => dir.deleteSync(recursive: true));
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder);
      final image = await recorder.endRecording().toImage(20, 20);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File(
        "${dir.path}/blank.png",
      ).writeAsBytesSync(data!.buffer.asUint8List());
    });
    File("${dir.path}/skin.xml").writeAsStringSync("""
<?xml version="1.0"?>
<WasabiXML version="1.2">
<bitmap id="blank" file="blank.png"/>
<container id="main">
  <layout id="normal" w="80" h="40" background="blank">
    <layer id="body" x="0" y="0" w="80" h="40"/>
  </layout>
</container>
</WasabiXML>""");
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;

    expect(skin.container("main")!.layout("normal")!.region, isNull);
  });
}
