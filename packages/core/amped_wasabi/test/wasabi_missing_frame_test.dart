import "dart:io";

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  testWidgets("a standard frame the skin lacks still shows its content", (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync("missing_frame");
    addTearDown(() => dir.deleteSync(recursive: true));
    File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<groupdef id="player.content">
  <layer id="art"/>
</groupdef>
<container id="main">
  <layout id="normal" w="275" h="116">
    <Wasabi:StandardFrame:NoStatus x="0" y="0" w="0" h="0"
      relatw="1" relath="1" content="player.content"/>
  </layout>
</container>
</WasabiXML>''');
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;

    final layout = skin.container("main")!.layout("normal")!;
    final content = layout.root.children.single.children.single;

    // Where the classic player's own frame puts it.
    expect(content.id, "player.content");
    expect(
      [
        for (final key in ["x", "y", "w", "h", "relatw", "relath"])
          content[key],
      ],
      ["5", "15", "-10", "-20", "1", "1"],
    );
    expect(content.children.single.id, "art");
  });
}
