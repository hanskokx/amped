import "dart:io";
import "dart:ui" as ui;

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/rendering.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "wasabi_view_test.dart" show FakeHost;

void main() {
  testWidgets("top-aligned text sits as deep as its font's cell puts it", (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync("text_top");
    addTearDown(() => dir.deleteSync(recursive: true));
    final skin = (await tester.runAsync(() async {
      // A font whose cell is taller than its size, as Arial's is.
      final bytes = File(
        "../amped_platform_ui/fonts/Roboto-Regular.ttf",
      ).readAsBytesSync();
      await (FontLoader(
        "Arial",
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
      File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<container id="main">
  <layout id="normal" w="60" h="60">
    <text id="stars" x="0" y="0" w="60" h="60" fontsize="40" text="*"
        valign="top" color="255,255,255"/>
  </layout>
</container>
</WasabiXML>''');
      return WasabiSkinData.load(Directory(dir.path));
    }))!;
    final key = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: key,
            child: WasabiLayoutView(
              skin: skin,
              layout: skin.container("main")!.layout("normal")!,
              host: FakeHost(),
              container: "main",
            ),
          ),
        ),
      ),
    );

    final top = await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      for (var y = 0; y < image.height; y++) {
        for (var x = 0; x < image.width; x++) {
          if (data!.getUint8((y * image.width + x) * 4 + 3) > 128) return y;
        }
      }
      return null;
    });
    // 40 is a 30 pixel font; with its whole cell above the baseline the
    // asterisk starts about 6 pixels down, not squeezed up to 2.
    expect(top, greaterThanOrEqualTo(5));
  });
}
