import "dart:io";
import "dart:ui" as ui;

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

/// A 4 x 4 PNG of one [color].
Future<List<int>> _filled(ui.Color color) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(color, ui.BlendMode.src);
  final image = await recorder.endRecording().toImage(4, 4);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

void main() {
  testWidgets("an alphabackground that shows nothing gives way", (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync("alpha_background");
    addTearDown(() => dir.deleteSync(recursive: true));
    await tester.runAsync(() async {
      File("${dir.path}/art.png").writeAsBytesSync(
        await _filled(const ui.Color(0xFF808080)),
      );
      File("${dir.path}/empty.png").writeAsBytesSync(
        await _filled(const ui.Color(0x00000000)),
      );
    });
    File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<bitmap id="plain" file="art.png"/>
<bitmap id="glow" file="art.png"/>
<bitmap id="empty" file="empty.png"/>
<container id="main">
  <layout id="normal" background="plain" alphabackground="glow"/>
  <layout id="hollow" background="plain" alphabackground="empty"/>
</container>
</WasabiXML>''');
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;
    Object? drawn(String id) =>
        skin.container("main")!.layout(id)!.root.background;

    expect(drawn("normal"), same(skin.bitmap("glow")));
    expect(drawn("hollow"), same(skin.bitmap("plain")));
  });
}
