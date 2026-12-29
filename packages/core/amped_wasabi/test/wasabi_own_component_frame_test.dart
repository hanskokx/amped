import "dart:io";

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  testWidgets("a skin's own component window holds the component", (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync("own_component_frame");
    addTearDown(() => dir.deleteSync(recursive: true));
    File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<container id="Component" dynamic="1" hold="@all@">
  <layout id="normal" w="200" h="100">
    <Wasabi:StandardFrame:Status x="0" y="0" w="0" h="0" relatw="1" relath="1"
      content="component.content.group"/>
  </layout>
</container>
</WasabiXML>''');
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;

    bool holds(WasabiObject object) =>
        object.tag == "windowholder" || object.children.any(holds);

    final window = skin.windowContainer("pl")!;
    expect(holds(window.layouts.first.root), isTrue);
  });
}
