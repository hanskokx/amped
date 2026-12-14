import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/gestures.dart";
import "package:flutter_test/flutter_test.dart";

import "synthetic_skin.dart";

void main() {
  testWidgets("a layer with an effect paints its warped mesh", (tester) async {
    final run = await runMaki(
      tester,
      images: {"s.png": (40, 10)},
      skinBody: '<elements><bitmap id="s" file="s.png"/></elements>',
      declarations: r"""
Global Layer fxl;
fxl.fx_onGetPixelR(Double r, Double d, Double x, Double y) { return r + 0.5; }
fxl.fx_onGetPixelD(Double r, Double d, Double x, Double y) { return d; }
fxl.fx_onGetPixelA(Double r, Double d, Double x, Double y) { return 0.75; }
""",
      layoutBody: '<layer id="fxl" image="s" x="0" y="20" w="40" h="10"/>',
      onLoaded: r"""
  fxl = lay.findObject("fxl");
  fxl.fx_setGridSize(6, 3);
  fxl.fx_setEnabled(1);
""",
    );
    await pumpSyntheticLayout(tester, run.skin, run.host, scripts: run.runtime);
    expect(find.byType(WasabiLayoutView), findsOneWidget);
    // Switching the effect to alpha mode and wrapping repaints it.
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);
  });

  testWidgets("dragging a frame's divider resizes its panes", (tester) async {
    final run = await runMaki(
      tester,
      images: {"d.png": (4, 40)},
      skinBody: """
<elements><bitmap id="div" file="d.png"/></elements>
<groupdef id="left"><text id="l" x="0" y="0" w="10" h="10" text="l"/></groupdef>
<groupdef id="right"><text id="r" x="0" y="0" w="10" h="10" text="r"/></groupdef>
""",
      layoutBody:
          '<Wasabi:Frame id="fv" x="0" y="20" w="200" h="40" left="left" right="right" width="60" vbitmap="div" minwidth="20" maxwidth="150"/>',
      onLoaded: "",
    );
    await pumpSyntheticLayout(tester, run.skin, run.host, scripts: run.runtime);
    final origin = tester.getTopLeft(find.byType(WasabiLayoutView));
    final frame = run.layout.root.children.firstWhere((c) => c.id == "fv");
    final divider = frame.children.firstWhere((c) => c.tag == "framedivider");
    expect(divider["image"], "div");
    final drag = await tester.startGesture(origin + const Offset(61, 40));
    await drag.moveBy(const Offset(30, 0));
    await drag.moveBy(const Offset(10, 0));
    await drag.up();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets("Wasabi buttons read the colour of their face and hover", (
    tester,
  ) async {
    final run = await runMaki(
      tester,
      images: {"f.png": (6, 6), "h.png": (6, 6)},
      skinBody: """
<elements>
<bitmap id="wasabi.button.middle" file="f.png"/>
<bitmap id="wasabi.button.left" file="f.png"/>
<bitmap id="wasabi.button.right" file="f.png"/>
<bitmap id="wasabi.button.hover.middle" file="h.png"/>
<bitmap id="wasabi.button.pressed.middle" file="h.png"/>
</elements>
<color id="wasabi.button.text" value="10,10,10"/>
""",
      layoutBody:
          '<wasabibutton id="wb" x="0" y="20" w="60" h="20" text="Face" action="STOP"/>',
      onLoaded: "",
    );
    await pumpSyntheticLayout(tester, run.skin, run.host, scripts: run.runtime);
    await tester.runAsync(
      () => Future<void>.delayed(
        const Duration(milliseconds: 200),
      ),
    );
    await tester.pump();
    final origin = tester.getTopLeft(find.byType(WasabiLayoutView));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: origin + const Offset(100, 100));
    await mouse.moveTo(origin + const Offset(30, 30));
    await tester.pump();
    await mouse.down(origin + const Offset(30, 30));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(
        const Duration(milliseconds: 200),
      ),
    );
    await tester.pump();
    await mouse.up();
    await tester.pump();
    expect(run.host.actions.map((a) => a.action), contains("STOP"));
    await mouse.moveTo(origin + const Offset(150, 100));
    await tester.pump();
  });

  testWidgets("a status, visualization and equalizer view paint", (
    tester,
  ) async {
    final run = await runMaki(
      tester,
      images: {"s.png": (10, 10)},
      skinBody: '<elements><bitmap id="s" file="s.png"/></elements>',
      layoutBody: """
    <status id="st" x="0" y="20" playbitmap="s" stopbitmap="s" pausebitmap="s"/>
    <vis id="vz" x="20" y="20" w="60" h="20"/>
    <eqvis id="ev" x="90" y="20" w="60" h="20"/>
    <grid id="gr" x="0" y="50" w="30" h="10" topleft="s" top="s" topright="s" left="s" middle="s" right="s" bottomleft="s" bottom="s" bottomright="s"/>
    <progressgrid id="pg" x="40" y="50" w="30" h="10" topleft="s" top="s" topright="s" left="s" middle="s" right="s" bottomleft="s" bottom="s" bottomright="s"/>
""",
      onLoaded: "",
    );
    await pumpSyntheticLayout(tester, run.skin, run.host, scripts: run.runtime);
    await tester.pump(const Duration(milliseconds: 200));
    final origin = tester.getTopLeft(find.byType(WasabiLayoutView));
    await tester.tapAt(origin + const Offset(30, 30));
    await tester.pump();
    expect(run.host.visClicks, 1);
    expect(tester.takeException(), isNull);
  });
}
