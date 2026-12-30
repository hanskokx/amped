import "dart:convert";
import "dart:io";

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

/// A 1 x 1 PNG.
const _png =
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA"
    "60e6kgAAAABJRU5ErkJggg==";

void main() {
  testWidgets("a layout with no height reaches to the bottom of its layers", (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync("layout_height");
    addTearDown(() => dir.deleteSync(recursive: true));
    File("${dir.path}/art.png").writeAsBytesSync(base64Decode(_png));
    File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<bitmap id="art" file="art.png"/>
<container id="main">
  <layout id="normal" w="50">
    <layer x="0" y="9" image="art"/>
    <layer x="0" y="2" h="30" image="art"/>
  </layout>
</container>
</WasabiXML>''');
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;

    final size = skin.container("main")?.layout("normal")?.size;

    expect(size?.width, 50);
    expect(size?.height, 32);
  });
}
