import "dart:io";
import "dart:ui" as ui;

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/rendering.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "wasabi_view_test.dart" show FakeHost;

void main() {
  testWidgets("a playlist that reaches past its group is not cut off", (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync("playlist_past_group");
    addTearDown(() => dir.deleteSync(recursive: true));
    File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<groupdef id="content">
  <component x="-19" y="-18" w="38" relatw="1" h="36" relath="1" param="guid:pl"/>
</groupdef>
<container id="pledit">
  <layout id="normal" w="100" h="80">
    <group id="content" x="30" y="30" w="40" h="20"/>
  </layout>
</container>
</WasabiXML>''');
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;

    final boundary = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: RepaintBoundary(
            key: boundary,
            child: WasabiLayoutView(
              skin: skin,
              layout: skin.container("pledit")!.layout("normal")!,
              host: FakeHost(),
              container: "pledit",
            ),
          ),
        ),
      ),
    );

    final alpha = await tester.runAsync(() async {
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await render.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      int at(int x, int y) => data!.getUint8((y * image.width + x) * 4 + 3);
      // Left of and above the group, inside the list; then beside both.
      return (at(15, 15), at(5, 5));
    });
    expect(alpha, (255, 0));
  });
}
