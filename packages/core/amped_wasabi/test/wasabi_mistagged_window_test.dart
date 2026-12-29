import "dart:io";

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  testWidgets("a library window tagged as the playlist is not the playlist", (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync("mistagged_window");
    addTearDown(() => dir.deleteSync(recursive: true));
    File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<container id="MediaLib" component="guid:pl">
  <layout id="normal" w="100" h="80">
    <component x="0" y="0" w="100" h="80" param="guid:ml"/>
  </layout>
</container>
<container id="Component" dynamic="1" hold="@all@">
  <layout id="normal" w="200" h="100">
    <windowholder x="0" y="0" w="200" h="100" hold="@all@"/>
  </layout>
</container>
</WasabiXML>''');
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;

    expect(skin.windowContainer("pl")?.id, "component.pl");
  });
}
