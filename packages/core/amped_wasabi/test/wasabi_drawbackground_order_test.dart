import "dart:io";

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  testWidgets("a background named after drawbackground=0 is drawn", (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync("drawbackground_order");
    addTearDown(() => dir.deleteSync(recursive: true));
    File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<groupdef id="off.after" background="art" drawbackground="0" w="40" h="20"/>
<groupdef id="off.before" drawbackground="0" background="art" w="40" h="20"/>
<container id="main">
  <layout id="normal" drawbackground="0" background="art" w="100" h="200">
    <group id="off.after" x="0" y="0"/>
    <group id="off.before" x="0" y="20"/>
    <group id="off.after" x="0" y="40" background="art"/>
  </layout>
</container>
</WasabiXML>''');
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;
    final layout = skin.container("main")!.layout("normal")!.root;

    expect(layout["drawbackground"], isNull);
    expect(
      [for (final group in layout.children) group["drawbackground"]],
      ["0", null, null],
    );
  });
}
