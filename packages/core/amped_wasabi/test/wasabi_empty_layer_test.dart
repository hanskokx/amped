import "dart:io";

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  testWidgets("a layer with no picture and no size takes no room", (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync("wasabi_empty_layer");
    addTearDown(() => dir.deleteSync(recursive: true));
    File("${dir.path}/skin.xml").writeAsStringSync("""
<?xml version="1.0"?>
<WasabiXML version="1.2">
<container id="main"><layout id="normal" w="80" h="40">
  <layer id="empty" x="10" y="0"/>
  <layer id="trap" x="10" y="0" w="20"/>
</layout></container>
</WasabiXML>""");
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;
    final children = skin.container("main")!.layout("normal")!.root.children;
    Rect rect(int i) => wasabiObjectRect(children[i], const Size(80, 40), skin);

    expect(rect(0).size, Size.zero);
    expect(rect(1).size, const Size(20, 0));
  });
}
