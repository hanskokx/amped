import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "synthetic_skin.dart";

const _bitmaps = '''
<elements>
<bitmap id="btn" file="b.png"/>
<bitmap id="btn.hover" file="b2.png"/>
<bitmap id="btn.down" file="b3.png"/>
<bitmap id="btn.active" file="b4.png"/>
<bitmap id="thumb" file="t.png"/>
<bitmap id="thumb.hover" file="t2.png"/>
<bitmap id="thumb.down" file="t3.png"/>
<bitmap id="st0" file="b.png"/>
<bitmap id="st1" file="b2.png"/>
</elements>
<color id="txt" value="200,220,255"/>
<color id="shadow" value="0,0,0"/>
''';

const _images = {
  "b.png": (20, 12),
  "b2.png": (20, 12),
  "b3.png": (20, 12),
  "b4.png": (20, 12),
  "t.png": (6, 12),
  "t2.png": (6, 12),
  "t3.png": (6, 12),
};

void main() {
  testWidgets("scripted buttons, sliders, texts and edits take the pointer", (
    tester,
  ) async {
    final run = await runMaki(
      tester,
      images: _images,
      skinBody: _bitmaps,
      declarations: r'''
Global Button b1;
Global Slider s1;
Global Int downs;
Global Int ups;
Global Int moved;
b1.onLeftButtonDown(int x, int y) { downs = downs + 1; note("down"); }
b1.onLeftButtonUp(int x, int y) { ups = ups + 1; }
b1.onRightButtonUp(int x, int y) { note("right"); }
b1.onEnterArea() { note("enter"); }
b1.onLeaveArea() { note("leave"); }
b1.onLeftClick() { note("click"); }
s1.onSetPosition(int p) { moved = p; }
s1.onSetFinalPosition(int p) { note("final"); }
''',
      layoutBody: '''
    <button id="b1" x="0" y="20" image="btn" hoverimage="btn.hover" downimage="btn.down" tooltip="Press me|twice"/>
    <togglebutton id="tg" x="30" y="20" image="btn" activeimage="btn.active" action="EQ_TOGGLE"/>
    <slider id="s1" x="0" y="40" w="100" h="12" thumb="thumb" hoverthumb="thumb.hover" downthumb="thumb.down" low="0" high="100"/>
    <slider id="vs" x="110" y="20" w="12" h="60" thumb="thumb" orientation="vertical" low="0" high="10"/>
    <Wasabi:HSlider id="hb" x="0" y="60" w="100" h="12"/>
    <Wasabi:VSlider id="vb" x="130" y="20" w="12" h="60"/>
    <text id="t1" x="0" y="80" w="100" h="14" text="Shadowed" color="txt" shadowcolor="shadow" shadowx="1" shadowy="1" align="center" fontsize="11" bold="1" italic="1" underline="1"/>
    <text id="t2" x="0" y="96" w="40" h="14" text="A very long text that scrolls" align="right" ticker="1"/>
    <songticker id="tick" x="50" y="96" w="60" h="14" ticker="1"/>
    <text id="t3" x="120" y="96" w="60" h="14" display="songname" valign="bottom" forcelowercase="1"/>
    <edit id="ed" x="0" y="112" w="100" h="14" text="start"/>
    <browser id="br" x="110" y="112" w="30" h="14"/>
    <browser id="cdcover" x="150" y="112" w="30" h="14"/>
    <boxframe id="bf" x="150" y="20" w="40" h="30" color="txt"/>
''',
      onLoaded: r'''
  b1 = lay.findObject("b1");
  s1 = lay.findObject("s1");
''',
    );
    run.host.config[const WasabiCfgAttrib(
          WasabiCfgAttrib.uiOptions,
          "Enable tooltips",
        )] =
        1;
    await pumpSyntheticLayout(
      tester,
      run.skin,
      run.host,
      scripts: run.runtime,
    );
    final origin = tester.getTopLeft(find.byType(WasabiLayoutView));
    Offset at(double x, double y) => origin + Offset(x, y);

    // Hovering a button shows its tooltip after a moment; leaving hides it.
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: at(190, 1));
    await mouse.moveTo(at(5, 26));
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text("Press me\ntwice"), findsOneWidget);
    await mouse.down(at(5, 26));
    await tester.pump();
    await mouse.up();
    await tester.pump();
    await mouse.moveTo(at(190, 1));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text("Press me\ntwice"), findsNothing);
    var text = run.runtime.find(run.layout.root, "log")!["#text"] ?? "";
    expect(text, contains("enter;"));
    expect(text, contains("down;"));
    expect(text, contains("click;"));
    expect(text, contains("leave;"));

    // A right click reaches the button's right-button handler.
    final right = await tester.startGesture(
      at(5, 26),
      buttons: kSecondaryButton,
    );
    await right.up();
    await tester.pump();
    text = run.runtime.find(run.layout.root, "log")!["#text"] ?? "";
    expect(text, contains("right;"));

    // A toggle button runs its action.
    await tester.tapAt(at(35, 26));
    await tester.pump();
    expect(run.host.actions.map((a) => a.action), contains("EQ_TOGGLE"));

    // Dragging the sliders' thumbs moves them.
    for (final (from, to) in [
      (at(3, 46), at(70, 46)),
      (at(116, 25), at(116, 70)),
      (at(5, 66), at(80, 66)),
      (at(136, 25), at(136, 60)),
    ]) {
      final drag = await tester.startGesture(from);
      await drag.moveTo(Offset.lerp(from, to, 0.5)!);
      await drag.moveTo(to);
      await tester.pump();
      await drag.up();
      await tester.pump();
    }
    text = run.runtime.find(run.layout.root, "log")!["#text"] ?? "";
    expect(text, contains("final;"));
    await mouse.moveTo(at(70, 46));
    await tester.pump();
    await mouse.moveTo(at(72, 46));
    await tester.pump();
    await mouse.moveTo(at(190, 1));

    // Tickers scroll over time.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 3));

    // An edit takes typing and key presses.
    await tester.tapAt(at(10, 118));
    await tester.pump();
    await tester.enterText(find.byType(EditableText), "typed");
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
