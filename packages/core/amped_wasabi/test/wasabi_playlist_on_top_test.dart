import "dart:io";
import "dart:ui" as ui;

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "wasabi_view_test.dart" show FakeHost;

void main() {
  testWidgets("art listed after the playlist does not cover it", (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync("playlist_on_top");
    addTearDown(() => dir.deleteSync(recursive: true));
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(
        recorder,
      ).drawColor(const ui.Color(0xFF808080), ui.BlendMode.src);
      final image = await recorder.endRecording().toImage(4, 4);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File("${dir.path}/art.png").writeAsBytesSync(data!.buffer.asUint8List());
    });
    File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<bitmap id="art" file="art.png"/>
<container id="pledit">
  <layout id="normal" w="100" h="80">
    <component x="10" y="10" w="80" h="60" param="guid:pl"/>
    <layer x="0" y="0" w="100" h="80" image="art"/>
  </layout>
</container>
</WasabiXML>''');
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: WasabiLayoutView(
            skin: skin,
            layout: skin.container("pledit")!.layout("normal")!,
            host: FakeHost(),
            container: "pledit",
          ),
        ),
      ),
    );

    expect(find.byType(WasabiPlaylistView).hitTestable(), findsOneWidget);
  });
}
