import "dart:io";
import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped_maki/amped_maki.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "wasabi_view_test.dart" show FakeHost;

/// A solid PNG, made with the engine's encoder.
Future<Uint8List> solidPng(int w, int h, [ui.Color? color]) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    ui.Paint()..color = color ?? const ui.Color(0xFF3366CC),
  );
  final image = await recorder.endRecording().toImage(w, h);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

/// Writes a skin whose `skin.xml` holds [body] (inside the root element)
/// next to the solid [images] (file name to size) and loads it.
Future<WasabiSkinData> loadSyntheticSkin(
  WidgetTester tester,
  String body, {
  Map<String, (int, int)> images = const {},
  Map<String, String> files = const {},
}) async {
  final dir = Directory.systemTemp.createTempSync("synthetic_skin");
  addTearDown(() => dir.deleteSync(recursive: true));
  for (final MapEntry(:key, :value) in images.entries) {
    final bytes = (await tester.runAsync(() => solidPng(value.$1, value.$2)))!;
    File("${dir.path}/$key").writeAsBytesSync(bytes);
  }
  for (final MapEntry(:key, :value) in files.entries) {
    File("${dir.path}/$key")
      ..createSync(recursive: true)
      ..writeAsStringSync(value);
  }
  File("${dir.path}/skin.xml").writeAsStringSync('''
<WinampAbstractionLayer version="1.0">
<skininfo><name>Synthetic</name></skininfo>
$body
</WinampAbstractionLayer>''');
  return (await tester.runAsync(() => WasabiSkinData.load(dir)))!;
}

/// Shows the `normal` layout of container [id] with an overlay around it.
Future<WasabiLayout> pumpSyntheticLayout(
  WidgetTester tester,
  WasabiSkinData skin,
  FakeHost host, {
  String id = "main",
  WasabiScriptRuntime? scripts,
  Map<String, Widget> components = const {},
}) async {
  final layout = skin.container(id)!.layout("normal")!;
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: const MediaQueryData(),
        child: Overlay(
          initialEntries: [
            OverlayEntry(
              builder: (context) => Align(
                alignment: Alignment.topLeft,
                child: WasabiLayoutView(
                  skin: skin,
                  layout: layout,
                  host: host,
                  container: id,
                  scripts: scripts,
                  components: components,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  return layout;
}

/// The node with [id] under [node].
WasabiObject? nodeById(WasabiObject node, String id) {
  if (node.id == id) return node;
  for (final child in node.children) {
    final found = nodeById(child, id);
    if (found != null) return found;
  }
  return null;
}

/// What [runMaki] leaves behind.
typedef MakiRun = ({
  String log,
  FakeHost host,
  WasabiScriptRuntime runtime,
  WasabiSkinData skin,
  WasabiLayout layout,
});

/// Compiles [script] and runs it in a skin whose main layout holds a `log`
/// text and [layoutBody]. [onLoaded] is the body of `System.onScriptLoaded`;
/// `note("...")` appends to the log, which is returned. [declarations] come
/// before it and may hold more globals and event handlers.
Future<MakiRun> runMaki(
  WidgetTester tester, {
  required String onLoaded,
  String declarations = "",
  String layoutBody = "",
  String skinBody = "",
  FakeHost? host,
  Map<String, (int, int)> images = const {},
  Map<String, String> files = const {},
}) async {
  final dir = Directory.systemTemp.createTempSync("maki_run");
  addTearDown(() => dir.deleteSync(recursive: true));
  final source = File("${dir.path}/s.m")
    ..writeAsStringSync('''
Global Text log;
Global Layout lay;
Function note(String what);
note(String what) { log.setText(log.getText() + what + ";"); }
$declarations
System.onScriptLoaded() {
  lay = getContainer("main").getLayout("normal");
  log = lay.findObject("log");
$onLoaded
}
''');
  File("${dir.path}/s.maki").writeAsBytesSync(compileMaki(source.path));
  for (final MapEntry(:key, :value) in images.entries) {
    final bytes = (await tester.runAsync(() => solidPng(value.$1, value.$2)))!;
    File("${dir.path}/$key").writeAsBytesSync(bytes);
  }
  for (final MapEntry(:key, :value) in files.entries) {
    File("${dir.path}/$key")
      ..createSync(recursive: true)
      ..writeAsStringSync(value);
  }
  File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<skininfo><name>Maki Run</name></skininfo>
<scripts><script file="s.maki"/></scripts>
$skinBody
<container id="main">
  <layout id="normal" w="200" h="120">
    <text id="log" x="0" y="0" w="200" h="10"/>
$layoutBody
  </layout>
</container>
</WasabiXML>''');
  final skin = (await tester.runAsync(() => WasabiSkinData.load(dir)))!;
  final fake = host ?? FakeHost();
  final runtime = WasabiScriptRuntime(skin: skin, host: fake, log: (_) {})
    ..start();
  addTearDown(runtime.dispose);
  final layout = skin.container("main")!.layout("normal")!;
  return (
    log: runtime.find(layout.root, "log")!["#text"] ?? "",
    host: fake,
    runtime: runtime,
    skin: skin,
    layout: layout,
  );
}
