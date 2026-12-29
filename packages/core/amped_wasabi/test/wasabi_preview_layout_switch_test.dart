import "dart:io";

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  testWidgets("a preview follows the layout a skin switches to", (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync("preview_switch");
    addTearDown(() => dir.deleteSync(recursive: true));
    File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<container id="main">
  <layout id="normal" w="100" h="80">
    <rect x="0" y="0" w="100" h="80" color="255,0,0" filled="1"/>
  </layout>
  <layout id="after" w="60" h="40">
    <rect x="0" y="0" w="60" h="40" color="0,255,0" filled="1"/>
  </layout>
</container>
</WasabiXML>''');
    late WasabiSkinPreviewController controller;
    await tester.runAsync(() async {
      controller = WasabiSkinPreviewController(
        directory: dir,
        name: "Intro",
        title: "Amped",
        settings: () async => (null, const <WasabiGammaSet>[]),
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: WasabiSkinPreview(controller: controller),
        ),
      );
      for (var i = 0; i < 200 && !controller.loaded; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    addTearDown(controller.dispose);
    await tester.pump();
    String shown() => tester
        .widget<WasabiLayoutView>(find.byType(WasabiLayoutView))
        .layout
        .id;
    expect(shown(), "normal");

    controller.host!.runAction(
      const WasabiAction("SWITCH", "after", container: "main"),
    );
    await tester.pump();

    expect(shown(), "after");
  });
}
