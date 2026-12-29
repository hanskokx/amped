import "dart:io";

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  testWidgets("a frame's own script runs beside the inherited one", (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync("frame_own_script");
    addTearDown(() => dir.deleteSync(recursive: true));
    File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<groupdef id="wasabi.standardframe.nostatusbar" inherit_content="scripts">
  <script id="standardframe.script" file="scripts/buttons.maki"/>
</groupdef>
<container id="pl">
  <layout id="normal" w="200" h="100">
    <Wasabi:StandardFrame:NoStatus x="0" y="0" w="0" h="0" relatw="1" relath="1"
      content="tracks"/>
  </layout>
</container>
</WasabiXML>''');
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;

    List<String?> scripts(WasabiObject object) => [
      if (object.tag == "script") object["file"],
      for (final child in object.children) ...scripts(child),
    ];

    expect(
      scripts(skin.container("pl")!.layouts.first.root),
      containsAll(["builtin:standardframe.maki", "scripts/buttons.maki"]),
    );
  });
}
