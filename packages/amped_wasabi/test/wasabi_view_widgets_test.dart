import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "synthetic_skin.dart";
import "wasabi_view_test.dart" show FakeHost;

const _elements = '''
<elements>
<bitmap id="wasabi.button.center" file="face.png"/>
<bitmap id="wasabi.button.hover.center" file="face2.png"/>
<bitmap id="wasabi.button.pressed.center" file="face3.png"/>
<bitmap id="wasabi.button.top.left" file="corner.png"/>
<bitmap id="wasabi.button.top.right" file="corner.png"/>
<bitmap id="wasabi.button.bottom.left" file="corner.png"/>
<bitmap id="wasabi.button.bottom.right" file="corner.png"/>
<bitmap id="wasabi.button.top" file="corner.png"/>
<bitmap id="wasabi.button.bottom" file="corner.png"/>
<bitmap id="wasabi.button.left" file="corner.png"/>
<bitmap id="wasabi.button.right" file="corner.png"/>
<bitmap id="wasabi.button.checkbox.pressed" file="mark.png"/>
</elements>
<color id="wasabi.button.text" value="255,255,255"/>
<color id="wasabi.button.hiliteText" value="255,255,0"/>
<color id="wasabi.button.dimmedText" value="128,128,128"/>
''';

const _images = {
  "face.png": (8, 8),
  "face2.png": (8, 8),
  "face3.png": (8, 8),
  "corner.png": (2, 2),
  "mark.png": (6, 6),
};

void main() {
  testWidgets("built-in controls: check boxes, radio buttons, buttons", (
    tester,
  ) async {
    final skin = await loadSyntheticSkin(tester, '''
$_elements
<container id="main"><layout id="normal" w="300" h="200">
  <checkbox id="plain" x="0" y="0" w="100" h="14" text="Plain" color="wasabi.button.text"/>
  <checkbox id="cfg" x="0" y="20" w="100" h="14" text="Cfg" cfgattrib="{00000000-0000-0000-0000-000000000001};Flag"/>
  <checkbox id="r1" x="0" y="40" w="100" h="14" text="One" radioid="g"/>
  <checkbox id="r2" x="0" y="60" w="100" h="14" text="Two" radioid="g" cfgattrib="{00000000-0000-0000-0000-000000000001};Two"/>
  <wasabibutton id="wb" x="0" y="80" w="80" h="21" text="Press" action="PLAY"/>
  <rect id="rc" x="100" y="0" w="30" h="30" color="wasabi.button.text" filled="1" edges="left|top"/>
  <boxframe id="bf" x="100" y="40" w="60" h="30"/>
</layout></container>''', images: _images);
    final host = FakeHost();
    final layout = await pumpSyntheticLayout(tester, skin, host);

    // A plain check box flips and shows the skin's marker.
    final plain = nodeById(layout.root, "plain")!;
    expect(plain["#active"], isNull);
    await tester.tap(find.text("Plain"));
    await tester.pump();
    expect(plain["#active"], "1");
    await tester.tap(find.text("Plain"));
    await tester.pump();
    expect(plain["#active"], "0");

    // A check box with a config attribute shows and sets the host's value.
    final cfg = nodeById(layout.root, "cfg")!;
    await tester.tap(find.text("Cfg"));
    await tester.pump();
    expect(host.config.values, contains(1));
    expect(cfg["#active"], "1");

    // Radio buttons switch each other off and stay on when pressed again.
    final one = nodeById(layout.root, "r1")!;
    final two = nodeById(layout.root, "r2")!;
    await tester.tap(find.text("One"));
    await tester.pump();
    expect(one["#active"], "1");
    await tester.tap(find.text("Two"));
    await tester.pump();
    expect(two["#active"], "1");
    expect(one["#active"], "0");
    await tester.tap(find.text("Two"));
    await tester.pump();
    expect(two["#active"], "1");
    await tester.tap(find.text("One"));
    await tester.pump();
    expect(two["#active"], "0");

    // The skin's button face runs its action; hover and press change look.
    final button = find.text("Press");
    expect(button, findsOneWidget);
    final mouse = await tester.createGesture();
    await mouse.addPointer(location: tester.getCenter(button));
    await tester.pump();
    await mouse.down(tester.getCenter(button));
    await tester.pump();
    await mouse.up();
    await tester.pump();
    expect(host.actions.single.action, "PLAY");
    await mouse.moveTo(const Offset(290, 190));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets("without button pieces a Wasabi button is a plain box", (
    tester,
  ) async {
    final skin = await loadSyntheticSkin(tester, '''
<container id="main"><layout id="normal" w="200" h="100">
  <wasabibutton id="wb" x="0" y="0" w="80" h="21" text="Go" action="STOP"/>
  <wasabibutton id="noaction" x="0" y="30" w="80" h="21" text="Idle"/>
</layout></container>''');
    final host = FakeHost();
    await pumpSyntheticLayout(tester, skin, host);
    await tester.tap(find.text("Go"));
    await tester.tap(find.text("Idle"));
    await tester.pump();
    expect(host.actions.map((a) => a.action), ["STOP"]);
  });

  testWidgets("tab sheets switch pages by tabs and by drop-down", (
    tester,
  ) async {
    final skin = await loadSyntheticSkin(tester, '''
<groupdef id="p1" name="Alpha"><checkbox id="a" x="0" y="0" w="60" h="14" text="InAlpha"/></groupdef>
<groupdef id="p2" name="Beta"><checkbox id="b" x="0" y="0" w="60" h="14" text="InBeta"/></groupdef>
<groupdef id="q1" name="First"><checkbox id="c" x="0" y="0" w="60" h="14" text="InFirst"/></groupdef>
<groupdef id="q2" name="Second"><checkbox id="d" x="0" y="0" w="60" h="14" text="InSecond"/></groupdef>
<container id="main"><layout id="normal" w="300" h="200">
  <Wasabi:TabSheet id="tabs" x="0" y="0" w="200" h="100" children="p1;p2"/>
  <Wasabi:TabSheet id="drop" x="0" y="110" w="200" h="80" type="2" children="q1;q2"/>
  <Wasabi:TabSheet id="empty" x="210" y="0" w="50" h="50"/>
</layout></container>''');
    final host = FakeHost();
    final layout = await pumpSyntheticLayout(tester, skin, host);

    expect(find.text("InAlpha"), findsOneWidget);
    expect(find.text("InBeta"), findsNothing);
    await tester.tap(find.text("Beta"));
    await tester.pump();
    expect(find.text("InBeta"), findsOneWidget);
    expect(find.text("InAlpha"), findsNothing);
    expect(nodeById(layout.root, "tabs")!["#page"], "1");
    expect(nodeById(layout.root, "p1")!["visible"], "0");
    expect(nodeById(layout.root, "p2")!["visible"], "1");
    // Choosing the page that is already shown does nothing.
    await tester.tap(find.text("Beta"));
    await tester.pump();
    expect(nodeById(layout.root, "tabs")!["#page"], "1");

    // The drop-down lists the pages in an overlay.
    expect(find.text("InFirst"), findsOneWidget);
    await tester.tap(find.text("First"));
    await tester.pump();
    expect(find.text("Second"), findsOneWidget);
    // Tapping outside closes the list.
    await tester.tapAt(const Offset(280, 190));
    await tester.pump();
    expect(find.text("Second"), findsNothing);
    await tester.tap(find.text("First"));
    await tester.pump();
    await tester.tap(find.text("Second"));
    await tester.pump();
    expect(find.text("InSecond"), findsOneWidget);
    expect(nodeById(layout.root, "drop")!["#page"], "1");
  });

  testWidgets("drop-down lists choose an item and show it", (tester) async {
    final skin = await loadSyntheticSkin(tester, '''
<container id="main"><layout id="normal" w="300" h="200">
  <dropdownlist id="dd" x="0" y="0" w="120" h="20" items="Red;Green;;Blue">
    <text id="label" w="100" h="14" text="x"/>
  </dropdownlist>
  <dropdownlist id="nodd" x="0" y="50" w="120" h="20" items="" default="None"/>
</layout></container>''');
    final host = FakeHost();
    final layout = await pumpSyntheticLayout(tester, skin, host);
    expect(find.text("Red"), findsOneWidget);
    await tester.tap(find.text("Red"));
    await tester.pump();
    expect(find.text("Green"), findsOneWidget);
    expect(find.text("Blue"), findsOneWidget);
    // A tap outside closes the list again.
    await tester.tapAt(const Offset(290, 190));
    await tester.pump();
    expect(find.text("Green"), findsNothing);

    await tester.tap(find.text("Red"));
    await tester.pump();
    await tester.tap(find.text("Blue"));
    await tester.pump();
    expect(nodeById(layout.root, "label")!["#text"], "Blue");
    expect(find.text("Blue"), findsOneWidget);
    // A list with no items opens nothing.
    await tester.tap(find.text("None"));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
