import "dart:io";

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  testWidgets("a layout that holds only missing groups is passed over", (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync("missing_group");
    addTearDown(() => dir.deleteSync(recursive: true));
    File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<groupdef id="frame"><rect x="0" y="0" w="10" h="10"/></groupdef>
<container id="pl">
  <layout id="misspelled" w="20" h="20"><group id="frmae"/></layout>
  <layout id="good" w="20" h="20"><group id="frame"/></layout>
</container>
<container id="other">
  <layout id="only" w="20" h="20"><group id="frmae"/></layout>
</container>
</WasabiXML>''');
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;

    List<String> layouts(String id) => [
      for (final layout in skin.container(id)!.layouts) layout.id,
    ];
    expect(layouts("pl"), ["good"]);
    expect(layouts("other"), ["only"]);
  });
}
