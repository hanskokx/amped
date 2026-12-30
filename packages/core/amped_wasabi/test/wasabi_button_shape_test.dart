import "dart:io";
import "dart:ui" as ui;

import "package:amped_maki/amped_maki.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "wasabi_view_test.dart" show FakeHost;

/// A 40 x 20 PNG, opaque on the [left] or the right half.
Future<List<int>> _half({required bool left}) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    left
        ? const ui.Rect.fromLTWH(0, 0, 20, 20)
        : const ui.Rect.fromLTWH(20, 0, 20, 20),
    ui.Paint()..color = const ui.Color(0xFF808080),
  );
  final image = await recorder.endRecording().toImage(40, 20);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

void main() {
  testWidgets(
    "buttons take the mouse over their pixels, rectrgn=1 over their box",
    (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync("wasabi_button_shape");
      addTearDown(() => dir.deleteSync(recursive: true));
      await tester.runAsync(() async {
        File("${dir.path}/left.png").writeAsBytesSync(await _half(left: true));
        File(
          "${dir.path}/right.png",
        ).writeAsBytesSync(await _half(left: false));
      });
      File("${dir.path}/skin.xml").writeAsStringSync("""
<?xml version="1.0"?>
<WasabiXML version="1.2">
<bitmap id="left" file="left.png"/>
<bitmap id="right" file="right.png"/>
<container id="main"><layout id="normal" w="40" h="60">
  <button id="a" action="PREV" x="0" y="0" image="left"/>
  <button id="b" action="NEXT" x="0" y="0" image="right"/>
  <button id="c" action="PLAY" x="0" y="30" image="left" rectrgn="1"/>
</layout></container>
</WasabiXML>""");
      final skin = (await tester.runAsync(
        () => WasabiSkinData.load(Directory(dir.path)),
      ))!;
      final host = FakeHost();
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
            ),
          ),
        ),
      );
      final origin = tester.getTopLeft(find.byType(WasabiLayoutView));
      Future<List<String>> tap(Offset at) async {
        host.actions.clear();
        await tester.tapAt(origin + at);
        return [for (final action in host.actions) action.action];
      }

      // Over its own pixels each; the transparent half lets the click through.
      expect(await tap(const Offset(5, 10)), ["PREV"]);
      expect(await tap(const Offset(35, 10)), ["NEXT"]);
      // A rectrgn="1" button takes its whole box, transparent part included.
      expect(await tap(const Offset(35, 40)), ["PLAY"]);
    },
  );

  testWidgets("a button its script watches still lets the mouse through its "
      "transparent pixels", (tester) async {
    final dir = Directory.systemTemp.createTempSync("wasabi_scripted_shape");
    addTearDown(() => dir.deleteSync(recursive: true));
    await tester.runAsync(() async {
      File("${dir.path}/left.png").writeAsBytesSync(await _half(left: true));
      File("${dir.path}/right.png").writeAsBytesSync(await _half(left: false));
    });
    final source = File("${dir.path}/watch.m")
      ..writeAsStringSync(r"""
#include <lib/std.mi>
Global Button watched;
System.onScriptLoaded() {
  watched = getScriptGroup().findObject("b");
}
watched.onEnterArea() {}
""");
    File("${dir.path}/watch.maki").writeAsBytesSync(compileMaki(source.path));
    File("${dir.path}/skin.xml").writeAsStringSync("""
<?xml version="1.0"?>
<WasabiXML version="1.2">
<bitmap id="left" file="left.png"/>
<bitmap id="right" file="right.png"/>
<groupdef id="buttons">
  <button id="a" action="PREV" x="0" y="0" image="left"/>
  <button id="b" action="NEXT" x="0" y="0" image="right"/>
  <script file="watch.maki"/>
</groupdef>
<container id="main"><layout id="normal" w="40" h="20">
  <group id="buttons" fitparent="1"/>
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

    await tester.tapAt(
      tester.getTopLeft(find.byType(WasabiLayoutView)) + const Offset(5, 10),
    );

    expect([for (final action in host.actions) action.action], ["PREV"]);
  });

  testWidgets("a many-state button, and one whose picture a script swaps, "
      "take the mouse over their pixels", (tester) async {
    final dir = Directory.systemTemp.createTempSync("wasabi_late_shape");
    addTearDown(() => dir.deleteSync(recursive: true));
    await tester.runAsync(() async {
      File("${dir.path}/left.png").writeAsBytesSync(await _half(left: true));
      File("${dir.path}/right.png").writeAsBytesSync(await _half(left: false));
      File("${dir.path}/other.png").writeAsBytesSync(await _half(left: false));
    });
    File("${dir.path}/skin.xml").writeAsStringSync("""
<?xml version="1.0"?>
<WasabiXML version="1.2">
<bitmap id="left" file="left.png"/>
<bitmap id="right" file="right.png"/>
<bitmap id="states0" file="right.png"/>
<bitmap id="states1" file="right.png"/>
<bitmap id="later" file="other.png"/>
<container id="main"><layout id="normal" w="40" h="60">
  <button id="a" action="PREV" x="0" y="0" image="left"/>
  <nstatesbutton id="b" x="0" y="0" nstates="2" image="states"/>
  <button id="c" action="PLAY" x="0" y="30" image="left"/>
  <button id="d" action="NEXT" x="0" y="30" image="right"/>
</layout></container>
</WasabiXML>""");
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;
    final layout = skin.container("main")!.layout("normal")!;
    // As a script's `setXmlParam("image", ...)` does.
    layout.root.children.last.attributes["image"] = "later";
    final host = FakeHost();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: WasabiLayoutView(
            skin: skin,
            layout: layout,
            host: host,
            container: "main",
          ),
        ),
      ),
    );
    // The swapped picture's pixels are read once it is shown.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    final origin = tester.getTopLeft(find.byType(WasabiLayoutView));

    await tester.tapAt(origin + const Offset(5, 10));
    await tester.tapAt(origin + const Offset(5, 40));

    expect(
      [for (final action in host.actions) action.action],
      [
        "PREV",
        "PLAY",
      ],
    );
  });
}
