import "dart:io";

import "package:amped_maki/amped_maki.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

import "wasabi_view_test.dart" show FakeHost;

void main() {
  testWidgets("a script sets an edit's autoenter and asks a layout about "
      "itself", (tester) async {
    final dir = Directory.systemTemp.createTempSync("maki_layout_queries");
    addTearDown(() => dir.deleteSync(recursive: true));
    final source = File("${dir.path}/area.m")
      ..writeAsStringSync(r"""
#include <lib/std.mi>
System.onScriptLoaded() {
  Group area = getScriptGroup();
  Edit field = area.findObject("field");
  field.setAutoEnter(true);
  Layout window = area.getParentLayout();
  if (window.isLayout() && !area.isLayout() && window.getDesktopAlpha()
      && window.getNumObjects() > 0 && field.getAutoEnter()) {
    area.findObject("answer").setXmlParam("x", "7");
  }
}
""");
    File("${dir.path}/area.maki").writeAsBytesSync(compileMaki(source.path));
    File("${dir.path}/skin.xml").writeAsStringSync("""
<?xml version="1.0"?>
<WasabiXML version="1.2">
<groupdef id="area">
  <edit id="field" x="0" y="0" w="10" h="10"/>
  <layer id="answer" x="0" y="0" w="1" h="1"/>
  <script file="area.maki"/>
</groupdef>
<container id="main"><layout id="normal" w="80" h="60">
  <group id="area" fitparent="1"/>
</layout></container>
</WasabiXML>""");
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;
    final logged = <String>[];
    final runtime = WasabiScriptRuntime(
      skin: skin,
      host: FakeHost(),
      log: logged.add,
    )..start();
    addTearDown(runtime.dispose);
    final area = skin.container("main")!.layout("normal")!.root.children.single;

    expect(logged, isEmpty);
    expect(
      area.children.firstWhere((c) => c.id == "answer").attributes["x"],
      "7",
    );
  });
}
