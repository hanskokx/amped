import "dart:io";

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  testWidgets("a path starting with / is found below the including file", (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync("rooted_include");
    addTearDown(() => dir.deleteSync(recursive: true));
    Directory("${dir.path}/frame").createSync();
    File("${dir.path}/frame/frame.xml").writeAsStringSync(
      '<groupdef id="framed"/>',
    );
    File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<include file="/frame/frame.xml"/>
<container id="main">
  <layout id="normal" w="10" h="10"/>
</container>
</WasabiXML>''');

    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;

    expect(skin.newGroup("framed"), isNotNull);
  });
}
