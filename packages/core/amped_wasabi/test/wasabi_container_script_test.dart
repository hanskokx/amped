import "dart:io";

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  testWidgets("a script in a container but outside its layouts is run", (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync("container_script");
    addTearDown(() => dir.deleteSync(recursive: true));
    File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<container id="main">
  <layout id="normal" w="10" h="10">
    <script file="inside.maki"/>
  </layout>
  <script file="beside.maki"/>
</container>
</WasabiXML>''');

    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;

    // The layout runs its own.
    expect([for (final s in skin.scripts) s["file"]], ["beside.maki"]);
  });
}
