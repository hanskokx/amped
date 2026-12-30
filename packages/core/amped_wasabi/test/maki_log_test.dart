import "dart:io";

import "package:amped_maki/amped_maki.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";

import "wasabi_view_test.dart" show FakeHost;

void main() {
  testWidgets("the app's log gets no words of a script's own", (tester) async {
    final dir = Directory.systemTemp.createTempSync("maki_log");
    addTearDown(() => dir.deleteSync(recursive: true));
    final source = File("${dir.path}/c.m")
      ..writeAsStringSync("""
#include <lib/std.mi>
System.onScriptLoaded() {
  messagebox("Secret Song", "Now playing", 0, "");
  debugstring("Secret Song", 0);
}
""");
    File(
      "${dir.path}/c.maki",
    ).writeAsBytesSync(compileMaki(source.path));
    File("${dir.path}/skin.xml").writeAsStringSync("""
<?xml version="1.0"?>
<WasabiXML version="1.2">
<scripts><script file="c.maki"/></scripts>
<container id="main"><layout id="normal" w="80" h="20"/></container>
</WasabiXML>""");
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;

    final logged = <String>[];
    final original = debugPrint;
    debugPrint = (message, {wrapWidth}) => logged.add("$message");
    try {
      WasabiScriptRuntime(skin: skin, host: FakeHost())
        ..start()
        ..dispose();
    } finally {
      debugPrint = original;
    }
    expect(logged, contains("MAKI: a script says something"));
    expect(logged, contains("MAKI: a script wrote a debug string"));
    expect("$logged", isNot(contains("Secret")));
  });
}
