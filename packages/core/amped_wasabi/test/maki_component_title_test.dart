import "dart:io";

import "package:amped_maki/amped_maki.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

import "wasabi_view_test.dart" show FakeHost;

void main() {
  testWidgets("a script hearing a title set to :componentname gets the "
      "window's name", (tester) async {
    final dir = Directory.systemTemp.createTempSync("maki_component_title");
    addTearDown(() => dir.deleteSync(recursive: true));
    final source = File("${dir.path}/upper.m")
      ..writeAsStringSync(r"""
#include <lib/std.mi>
Global Text title;
System.onScriptLoaded() {
  title = getScriptGroup().findObject("title");
  title.setText(":componentname");
}
title.onTextChanged(String txt) {
  if (txt != strupper(txt)) setText(strupper(txt));
}
""");
    File("${dir.path}/upper.maki").writeAsBytesSync(compileMaki(source.path));
    File("${dir.path}/skin.xml").writeAsStringSync("""
<?xml version="1.0"?>
<WasabiXML version="1.2">
<container id="main" name="Playlist Editor"><layout id="normal" w="80" h="20">
  <text id="title" w="80" h="20" default=":componentname"/>
  <script file="upper.maki"/>
</layout></container>
</WasabiXML>""");
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;
    final scripts = WasabiScriptRuntime(skin: skin, host: FakeHost())..start();
    addTearDown(scripts.dispose);

    final title = skin.container("main")!.layout("normal")!.root.children.first;
    expect(title.attributes["#text"], "PLAYLIST EDITOR");
  });
}
