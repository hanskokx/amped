import "dart:io";

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  testWidgets("naming an alphabackground turns desktop alpha on", (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync("alpha_background");
    addTearDown(() => dir.deleteSync(recursive: true));
    File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<container id="main">
  <layout id="normal" w="20" h="20" background="a" alphabackground="a"/>
  <layout id="off" w="20" h="20" alphabackground="a" desktopalpha="0"/>
  <layout id="plain" w="20" h="20" background="a"/>
</container>
</WasabiXML>''');
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;

    String? alpha(String id) =>
        skin.container("main")!.layout(id)!.root["desktopalpha"];
    expect((alpha("normal"), alpha("off"), alpha("plain")), ("1", "0", null));
  });
}
