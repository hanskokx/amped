import "dart:io";

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/gestures.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "amped_modern_skin.dart";
import "wasabi_view_test.dart" show FakeHost;

final Directory _modern = ampedModern;

Widget _list(WasabiSkinData skin, FakeHost host, WasabiObject object) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 200,
          height: 72,
          child: WasabiColorThemesView(skin: skin, host: host, object: object),
        ),
      ),
    );

void main() {
  late WasabiSkinData skin;
  late FakeHost host;
  late WasabiObject object;

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(_list(skin, host, object));
  }

  setUp(() async {
    skin = await WasabiSkinData.load(_modern);
    host = FakeHost();
    object = WasabiObject("colorthemes:list", {}, const []);
  });

  group("saved themes and sharing", () {
    test("sharing is on until switched off", () {
      expect(wasabiSharesColorTheme(host), isTrue);
      wasabiShareColorTheme(host, share: false);
      expect(wasabiSharesColorTheme(host), isFalse);
      wasabiShareColorTheme(host, share: true);
      expect(wasabiSharesColorTheme(host), isTrue);
    });

    test("an unshared skin reads its own theme, then the shared one", () {
      expect(wasabiSavedColorTheme(host, "A"), isNull);
      host.writePrivate(wasabiColorThemesSection, "A", "Mine");
      host.writePrivate(
        wasabiColorThemesSection,
        wasabiSharedColorThemeKey,
        "Shared",
      );
      expect(wasabiSavedColorTheme(host, "A"), "Shared");
      wasabiShareColorTheme(host, share: false);
      expect(wasabiSavedColorTheme(host, "A"), "Mine");
      expect(wasabiSavedColorTheme(host, "B"), isNull);
    });

    test("selecting an unknown theme changes nothing", () async {
      await wasabiSelectColorTheme(skin, host, "No such theme");
      expect(host.readPrivate(wasabiColorThemesSection, skin.name), isNull);
    });

    test("actions on objects that are not color theme lists are ignored", () {
      final other = WasabiObject("button", {}, const []);
      expect(
        wasabiColorThemeAction(skin, host, other, "colorthemes_next"),
        isFalse,
      );
      expect(wasabiColorThemeAction(skin, host, object, "bogus"), isFalse);
      final mgr = WasabiObject("colorthemes:mgr", {}, const []);
      expect(
        wasabiColorThemeAction(skin, host, mgr, "colorthemes_switch"),
        isFalse,
      );
      expect(
        wasabiColorThemeAction(skin, host, mgr, "COLORTHEMES_NEXT"),
        isTrue,
      );
    });

    test("selected theme is the clicked row, else the current theme", () {
      expect(
        wasabiSelectedColorTheme(skin, object),
        skin.colorThemes.current?.name,
      );
      object.attributes["#selected"] = "Foo";
      expect(wasabiSelectedColorTheme(skin, object), "Foo");
    });
  });

  group("WasabiColorThemesView", () {
    testWidgets("a click selects a row and a double-click switches", (
      tester,
    ) async {
      await pump(tester);
      final names = skin.colorThemes.names;
      expect(names.length, greaterThan(4));
      // The list starts scrolled so the theme that is on shows.
      final scroll =
          ((names.indexOf(skin.colorThemes.current!.name) + 1) * 18 - 72)
              .clamp(0, names.length * 18 - 72)
              .toDouble();
      final top = tester.getTopLeft(find.byType(WasabiColorThemesView));
      // The row under a tap [y] pixels down the list.
      String rowAt(double y) => names[((y + scroll) / 18).floor()];

      await tester.tapAt(top + const Offset(10, 5));
      await tester.pump();
      expect(object["#selected"], rowAt(5));
      expect(host.readPrivate(wasabiColorThemesSection, skin.name), isNull);

      await tester.tapAt(top + const Offset(10, 30));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(top + const Offset(10, 30));
      await tester.pump();
      expect(object["#selected"], rowAt(30));
      expect(host.readPrivate(wasabiColorThemesSection, skin.name), rowAt(30));
      await tester.pump();

      // Clicking below the last row selects nothing new.
      object.attributes.remove("#selected");
      await tester.tapAt(top + const Offset(10, 1000));
      expect(object["#selected"], isNull);
    });

    testWidgets("the wheel and trackpad scroll within bounds", (tester) async {
      await pump(tester);
      final center = tester.getCenter(find.byType(WasabiColorThemesView));
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(pointer.hover(center));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 36)));
      await tester.pump();
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 10000)));
      await tester.pump();
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, -10000)));
      await tester.pump();

      final pad = TestPointer(2, PointerDeviceKind.trackpad);
      await tester.sendEventToBinding(pad.panZoomStart(center));
      await tester.sendEventToBinding(
        pad.panZoomUpdate(center, pan: const Offset(0, -30)),
      );
      await tester.sendEventToBinding(pad.panZoomEnd());
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets("the scrollbar's buttons, track and thumb scroll the list", (
      tester,
    ) async {
      await pump(tester);
      final box = tester.getRect(find.byType(WasabiColorThemesView));
      final barX = box.right - 4;

      Future<void> press(double y, {double dragTo = double.nan}) async {
        final gesture = await tester.startGesture(Offset(barX, box.top + y));
        if (!dragTo.isNaN) {
          await gesture.moveTo(Offset(barX, box.top + dragTo));
        }
        await gesture.up();
        await tester.pump();
      }

      await press(box.height - 2); // the down button
      await press(box.height - 2);
      await press(box.height - 2);
      await press(1); // the up button
      await press(box.height / 2); // the track below or above the thumb
      await press(box.height / 2);
      await press(30, dragTo: 60); // dragging whatever is there
      await press(5, dragTo: 70);
      expect(tester.takeException(), isNull);
    });

    testWidgets("a secondary button press does nothing", (tester) async {
      await pump(tester);
      final origin = tester.getTopLeft(find.byType(WasabiColorThemesView));
      final gesture = await tester.startGesture(
        origin + const Offset(10, 10),
        buttons: kSecondaryButton,
      );
      await gesture.up();
      expect(object["#selected"], isNull);
    });

    testWidgets("repaints when the theme changes", (tester) async {
      await pump(tester);
      await tester.runAsync(() async {
        await wasabiSelectColorTheme(
          skin,
          host,
          skin.colorThemes.names.last,
        );
        await skin.colorThemes.settled;
      });
      await tester.pump();
      expect(
        host.readPrivate(wasabiColorThemesSection, skin.name),
        skin.colorThemes.names.last,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      "a skin without list colors or scrollbar bitmaps still paints",
      (
        tester,
      ) async {
        final dir = Directory.systemTemp.createTempSync("themes_plain");
        addTearDown(() => dir.deleteSync(recursive: true));
        File("${dir.path}/skin.xml").writeAsStringSync('''
<WinampAbstractionLayer version="1.0">
<skininfo><name>Plain</name></skininfo>
<container id="main"><layout id="normal" w="10" h="10"/></container>
</WinampAbstractionLayer>''');
        final plain = (await tester.runAsync(() => WasabiSkinData.load(dir)))!;
        await tester.pumpWidget(_list(plain, host, object));
        expect(find.byType(WasabiColorThemesView), findsOneWidget);
        await tester.tapAt(const Offset(10, 5));
        final bar = tester.getTopRight(find.byType(WasabiColorThemesView));
        await tester.tapAt(bar + const Offset(-5, 20));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
