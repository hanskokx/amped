import "dart:io";

import "package:amped_maki/amped_maki.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

import "wasabi_view_test.dart" show FakeHost;

/// A skin in [dir] whose script is [script] and whose skin.xml also holds
/// [xml].
void _skin(Directory dir, {String script = "", String xml = ""}) {
  final source = File("${dir.path}/c.m")
    ..writeAsStringSync("""
#include <lib/std.mi>
#include <lib/pldir.mi>
#include "../lib/ClassicProFile.mi"
Global Int depth, runs;
$script
""");
  File("${dir.path}/c.maki").writeAsBytesSync(compileMaki(source.path));
  File("${dir.path}/skin.xml").writeAsStringSync("""
<WasabiXML version="1.2">
<scripts><script file="c.maki"/></scripts>
$xml
<container id="main"><layout id="normal" w="80" h="20"><text id="log" x="0" y="0" w="80" h="10"/></layout></container>
</WasabiXML>""");
}

void main() {
  late Directory dir;
  final copied = <String>[];

  setUp(() {
    dir = Directory.systemTemp.createTempSync("untrusted_preview");
    copied.clear();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<WasabiScriptRuntime> start(
    WidgetTester tester, {
    required bool preview,
  }) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == "Clipboard.setData") {
          copied.add((call.arguments as Map)["text"] as String);
        }
        return null;
      },
    );
    final skin = (await tester.runAsync(() => WasabiSkinData.load(dir)))!;
    final runtime = WasabiScriptRuntime(
      skin: skin,
      host: FakeHost(),
      preview: preview,
      log: (_) {},
    )..start();
    addTearDown(runtime.dispose);
    return runtime;
  }

  String log(WasabiScriptRuntime runtime) =>
      runtime.find(
        runtime.skin.container("main")!.layout("normal")!.root,
        "log",
      )!["#text"] ??
      "";

  testWidgets("a script writes the clipboard only when the user asks", (
    tester,
  ) async {
    _skin(
      dir,
      script: """
System.onScriptLoaded() { setClipboardText("unasked"); }
System.onKeyDown(String key) { setClipboardText("asked"); }
""",
    );
    final runtime = await start(tester, preview: false);
    expect(copied, isEmpty);
    runtime.keyEvent("a", down: true);
    expect(copied, ["asked"]);
  });

  testWidgets("a preview reaches no clipboard and none of the user's files", (
    tester,
  ) async {
    final other = Directory.systemTemp.createTempSync("users_own");
    addTearDown(() => other.deleteSync(recursive: true));
    File("${other.path}/private.txt").writeAsStringSync("1234");
    _skin(
      dir,
      script:
          """
System.onScriptLoaded() {
  List found = new List;
  Text log = getContainer("main").getLayout("normal").findObject("log");
  log.setText(integerToString(ClassicProFile.findFiles("${other.path}", "*.*", found)) + " " + integerToString(getFileSize("${other.path}/private.txt")));
}
System.onKeyDown(String key) { setClipboardText("asked"); }
""",
    );
    final runtime = await start(tester, preview: true);
    runtime.keyEvent("a", down: true);
    expect(copied, isEmpty);
    expect(log(runtime), "-1 0");
  });

  testWidgets("events that fire events share one budget", (tester) async {
    _skin(
      dir,
      script: """
System.onVolumeChanged(int v) {
  runs = runs + 1;
  if (depth < 40) {
    depth = depth + 1;
    System.onVolumeChanged(v);
    System.onVolumeChanged(v);
    depth = depth - 1;
  }
}
System.onScriptLoaded() { System.onVolumeChanged(1); }
""",
    );
    // Without a shared budget this runs 2^40 handlers.
    await start(tester, preview: true);
  });

  testWidgets("a file included under another name is read once", (
    tester,
  ) async {
    Directory("${dir.path}/x").createSync();
    Directory("${dir.path}/y").createSync();
    File("${dir.path}/a.xml").writeAsStringSync(
      '<include file="x/../a.xml"/><include file="y/../a.xml"/>',
    );
    _skin(dir, xml: '<include file="a.xml"/>');
    await start(tester, preview: true);
  });

  test("groups that multiply without end are refused", () async {
    final groups = StringBuffer('<groupdef id="g0"><layer/></groupdef>');
    for (var i = 1; i <= 8; i++) {
      groups.write('<groupdef id="g$i">');
      groups.write('<group id="g${i - 1}"/>' * 10);
      groups.write("</groupdef>");
    }
    File("${dir.path}/skin.xml").writeAsStringSync("""
<WasabiXML version="1.2">$groups
<container id="main"><layout id="normal" w="9" h="9"><group id="g8"/></layout></container>
</WasabiXML>""");
    await expectLater(WasabiSkinData.load(dir), throwsFormatException);
  });
}
