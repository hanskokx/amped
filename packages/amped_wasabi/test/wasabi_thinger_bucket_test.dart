import "dart:io";
import "dart:ui" as ui;

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/gestures.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "wasabi_view_test.dart" show FakeHost;

Future<List<int>> _png(int w, int h) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    ui.Paint()..color = const ui.Color(0xFF3366CC),
  );
  final image = await recorder.endRecording().toImage(w, h);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Future<WasabiSkinData> _skin(
  WidgetTester tester, {
  bool withBitmaps = false,
}) async {
  final dir = Directory.systemTemp.createTempSync("thinger_skin");
  addTearDown(() => dir.deleteSync(recursive: true));
  final bitmaps = StringBuffer();
  if (withBitmaps) {
    final bytes = (await tester.runAsync(() => _png(44, 34)))!;
    File("${dir.path}/b.png").writeAsBytesSync(bytes);
    for (final item in wasabiThingerItems) {
      for (final suffix in ["", ".hilited", ".selected"]) {
        bitmaps.write('<bitmap id="${item.bitmap}$suffix" file="b.png"/>');
      }
    }
  }
  File("${dir.path}/skin.xml").writeAsStringSync('''
<WinampAbstractionLayer version="1.0">
<skininfo><name>Thinger</name></skininfo>
<elements>$bitmaps</elements>
<container id="main"><layout id="normal" w="200" h="34"/></container>
</WinampAbstractionLayer>''');
  return (await tester.runAsync(() => WasabiSkinData.load(dir)))!;
}

Widget _bucket(
  WasabiSkinData skin,
  FakeHost host,
  WasabiObject object,
  List<String?> hovered,
) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: 300,
      height: 34,
      child: WasabiComponentBucket(
        object: object,
        size: const Size(300, 34),
        skin: skin,
        host: host,
        container: "main",
        onHover: hovered.add,
      ),
    ),
  ),
);

void main() {
  for (final withBitmaps in [false, true]) {
    final kind = withBitmaps ? "the skin's bitmaps" : "the built-in glyphs";
    group("WasabiComponentBucket with $kind", () {
      testWidgets("a click toggles the window, a drag off does not", (
        tester,
      ) async {
        final skin = await _skin(tester, withBitmaps: withBitmaps);
        final host = FakeHost();
        final hovered = <String?>[];
        final object = WasabiObject("componentbucket", {}, const []);
        await tester.pumpWidget(_bucket(skin, host, object, hovered));

        final origin = tester.getTopLeft(find.byType(WasabiComponentBucket));
        // The second button starts at 2 + 44 + 2.
        final second = origin + const Offset(60, 17);

        await tester.tapAt(second);
        await tester.pump();
        expect(host.actions.map((a) => (a.action, a.param, a.container)), [
          ("TOGGLE", "guid:ml", "main"),
        ]);

        // Pressing and letting go away from the button does nothing.
        final gesture = await tester.startGesture(second);
        await gesture.moveTo(origin + const Offset(290, 17));
        await gesture.up();
        await tester.pump();
        expect(host.actions, hasLength(1));

        // A cancelled press does nothing either.
        final cancelled = await tester.startGesture(second);
        await cancelled.cancel();
        await tester.pump();
        expect(host.actions, hasLength(1));

        // The right button does not press.
        final right = await tester.startGesture(
          second,
          buttons: kSecondaryButton,
        );
        await right.up();
        await tester.pump();
        expect(host.actions, hasLength(1));
      });

      testWidgets("hovering names the window and leaving clears it", (
        tester,
      ) async {
        final skin = await _skin(tester, withBitmaps: withBitmaps);
        final host = FakeHost()..open.add("guid:pl");
        final hovered = <String?>[];
        final object = WasabiObject("componentbucket", {}, const []);
        await tester.pumpWidget(_bucket(skin, host, object, hovered));
        final origin = tester.getTopLeft(find.byType(WasabiComponentBucket));

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(900, 900));
        await mouse.moveTo(origin + const Offset(10, 17));
        await tester.pump();
        expect(hovered, ["Playlist Editor"]);
        await mouse.moveTo(origin + const Offset(60, 17));
        await tester.pump();
        expect(hovered, ["Playlist Editor", null, "Amped Library"]);
        await mouse.moveTo(const Offset(900, 900));
        await tester.pump();
        expect(hovered.last, isNull);
      });

      testWidgets("a turned page moves the buttons along", (tester) async {
        final skin = await _skin(tester, withBitmaps: withBitmaps);
        final host = FakeHost();
        final object = WasabiObject("componentbucket", {
          "#scroll": "46",
          "leftmargin": "0",
          "spacing": "0",
        }, const []);
        await tester.pumpWidget(_bucket(skin, host, object, []));
        final origin = tester.getTopLeft(find.byType(WasabiComponentBucket));
        // The first button is scrolled out; the second is at the left edge.
        await tester.tapAt(origin + const Offset(5, 17));
        await tester.pump();
        expect(host.actions.single.param, "guid:ml");
        expect(
          wasabiThingerExtent(object, const Size(300, 34), skin),
          closeTo(wasabiThingerItems.length * 44.0, 0.01),
        );
      });
    });
  }
}
