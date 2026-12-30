import "dart:io";

import "package:amped_maki/amped_maki.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

import "wasabi_view_test.dart" show FakeHost;

void main() {
  testWidgets("a script reads back the XML value of an object it has moved", (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync("maki_xml_param");
    addTearDown(() => dir.deleteSync(recursive: true));
    final source = File("${dir.path}/area.m")
      ..writeAsStringSync(r"""
#include <lib/std.mi>
Global Group area;
Global GuiObject slid;
System.onScriptLoaded() {
  area = getScriptGroup();
  slid = area.findObject("slid");
  slid.setTargetX(500);
  slid.setTargetSpeed(0);
  slid.gotoTarget();
}
slid.onTargetReached() {
  area.findObject("after.slide").setXmlParam("x", slid.getXmlParam("x"));
  GuiObject moved = area.findObject("moved");
  moved.resize(500, 0, 1, 1);
  area.findObject("after.resize").setXmlParam("x", moved.getXmlParam("x"));
  moved.setXmlParam("x", "30");
  area.findObject("after.set").setXmlParam("x", moved.getXmlParam("x"));
}
""");
    File("${dir.path}/area.maki").writeAsBytesSync(compileMaki(source.path));
    File("${dir.path}/skin.xml").writeAsStringSync("""
<?xml version="1.0"?>
<WasabiXML version="1.2">
<groupdef id="area">
  <layer id="slid" x="10" y="0" w="1" h="1"/>
  <layer id="moved" x="20" y="0" w="1" h="1"/>
  <layer id="after.slide" x="0" y="0" w="1" h="1"/>
  <layer id="after.resize" x="0" y="0" w="1" h="1"/>
  <layer id="after.set" x="0" y="0" w="1" h="1"/>
  <script file="area.maki"/>
</groupdef>
<container id="main">
  <layout id="normal" w="80" h="60">
    <group id="area" fitparent="1"/>
  </layout>
</container>
</WasabiXML>""");
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;
    final runtime = WasabiScriptRuntime(skin: skin, host: FakeHost())..start();
    addTearDown(runtime.dispose);
    await tester.pump(const Duration(milliseconds: 100));
    final area = skin.container("main")!.layout("normal")!.root.children.single;
    String? x(String id) =>
        area.children.firstWhere((c) => c.id == id).attributes["x"];

    expect(x("slid"), "500", reason: "the object does move");
    expect(x("after.slide"), "10");
    expect(x("after.resize"), "20");
    expect(x("after.set"), "30");
  });
}
