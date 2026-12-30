import "dart:io";
import "dart:ui" as ui;

import "package:amped_maki/amped_maki.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "wasabi_view_test.dart" show FakeHost;

/// A 40 x 20 PNG, opaque from [from] to [to] across.
Future<List<int>> _strip(double from, double to) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    ui.Rect.fromLTRB(from, 0, to, 20),
    ui.Paint()..color = const ui.Color(0xFF808080),
  );
  final image = await recorder.endRecording().toImage(40, 20);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

/// Loads a skin with a button under `over`, taps at x [at] and returns the
/// actions run.
Future<List<String>> _tap(
  WidgetTester tester, {
  required String over,
  required List<double> at,
  String? script,
}) async {
  final dir = Directory.systemTemp.createTempSync("wasabi_group_click");
  addTearDown(() => dir.deleteSync(recursive: true));
  await tester.runAsync(() async {
    File("${dir.path}/all.png").writeAsBytesSync(await _strip(0, 40));
    File("${dir.path}/right.png").writeAsBytesSync(await _strip(20, 40));
  });
  if (script != null) {
    final source = File("${dir.path}/watch.m")..writeAsStringSync(script);
    File("${dir.path}/watch.maki").writeAsBytesSync(compileMaki(source.path));
  }
  File("${dir.path}/skin.xml").writeAsStringSync("""
<?xml version="1.0"?>
<WasabiXML version="1.2">
<bitmap id="all" file="all.png"/>
<bitmap id="right" file="right.png"/>
<groupdef id="empty"/>
<groupdef id="shaped" background="right"/>
<container id="main"><layout id="normal" w="40" h="20">
  <button id="a" action="PLAY" x="0" y="0" image="all"/>
  $over
  ${script == null ? "" : '<script file="watch.maki"/>'}
</layout></container>
</WasabiXML>""");
  final skin = (await tester.runAsync(
    () => WasabiSkinData.load(Directory(dir.path)),
  ))!;
  final host = FakeHost();
  final scripts = WasabiScriptRuntime(skin: skin, host: host)..start();
  addTearDown(scripts.dispose);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: WasabiLayoutView(
          skin: skin,
          layout: skin.container("main")!.layout("normal")!,
          host: host,
          container: "main",
          scripts: scripts,
        ),
      ),
    ),
  );
  final origin = tester.getTopLeft(find.byType(WasabiLayoutView));
  final actions = <String>[];
  for (final x in at) {
    host.actions.clear();
    await tester.tapAt(origin + Offset(x, 10));
    actions.addAll([for (final action in host.actions) action.action]);
  }
  return actions;
}

void main() {
  testWidgets("a group its script watches, with no picture, takes no clicks", (
    tester,
  ) async {
    final actions = await _tap(
      tester,
      over: '<group id="empty" x="0" y="0" w="40" h="20"/>',
      at: [10],
      script: r"""
#include <lib/std.mi>
Global Group watched;
System.onScriptLoaded() {
  watched = getScriptGroup().findObject("empty");
}
watched.onEnterArea() {}
""",
    );

    expect(actions, ["PLAY"]);
  });

  testWidgets("a group's background takes clicks only where it is solid", (
    tester,
  ) async {
    final actions = await _tap(
      tester,
      over: '<group id="shaped" x="0" y="0" w="40" h="20"/>',
      at: [10, 30],
    );

    // The see-through left half reaches the button; the solid right does not.
    expect(actions, ["PLAY"]);
  });
}
