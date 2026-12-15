import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "support/fakes.dart";

void main() {
  late FakeHost host;

  Future<void> pump(WidgetTester tester, {bool shade = false}) async {
    await tester.runAsync(() async => host = await makeHost());
    host.player.eqShade = shade;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 275,
            height: shade ? 14 : 116,
            child: SkinButtonScope(
              child: ListenableBuilder(
                listenable: host,
                builder: (_, _) => EqWindow(host: host),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> click(WidgetTester tester, double x, double y) async {
    await tester.tapAt(Offset(x, y));
    await tester.pump(const Duration(milliseconds: 20));
  }

  testWidgets("ON and AUTO toggle", (tester) async {
    await pump(tester);
    await click(tester, 25, 24);
    await click(tester, 55, 24);
    expect(host.player.calls, ["setEqEnabled false", "setEqAuto true"]);
  });

  testWidgets("the presets button opens the presets menu", (tester) async {
    await pump(tester);
    await click(tester, 235, 24);
    expect(host.menus, [ClassicMenu.eqPresets]);
  });

  testWidgets("shade and close buttons", (tester) async {
    await pump(tester);
    await click(tester, 258, 7);
    await click(tester, 268, 7);
    expect(host.player.calls, ["eqShade"]);
    expect(host.calls, ["setOpen eq false"]);
  });

  testWidgets("pressing a slider sets its value and shows it", (
    tester,
  ) async {
    await pump(tester);
    final gesture = await tester.startGesture(const Offset(27, 38 + 10));
    await tester.pump();
    expect(host.player.calls.single, startsWith("setPreamp"));
    expect(host.songTitleOverride.value, startsWith("EQ: Preamp: "));
    await gesture.up();
    await tester.pump();
    expect(host.songTitleOverride.value, isNull);
  });

  testWidgets("the middle of a slider snaps to zero", (tester) async {
    await pump(tester);
    // Value 31 is 0 dB; the band sits at y = 38 + 31 * 52 / 64 + 5.
    final gesture = await tester.startGesture(const Offset(84, 38 + 25.2 + 5));
    await tester.pump();
    expect(host.player.calls.single, "setEqBand 0 31");
    expect(host.songTitleOverride.value, "EQ: 70Hz: +0.0 DB");
    await gesture.up();
  });

  testWidgets("dragging across bands paints them in one stroke", (
    tester,
  ) async {
    await pump(tester);
    final gesture = await tester.startGesture(const Offset(84, 50));
    await gesture.moveTo(const Offset(84 + 18, 60));
    await gesture.moveTo(const Offset(84 + 36, 70));
    await tester.pump();
    final bands = [
      for (final c in host.player.calls)
        if (c.startsWith("setEqBand")) int.parse(c.split(" ")[1]),
    ];
    expect(bands.toSet(), containsAll([0, 1, 2]));
    await gesture.up();
    await tester.pump();
    expect(host.songTitleOverride.value, isNull);
  });

  testWidgets("dragging off the bands into a gap changes nothing more", (
    tester,
  ) async {
    await pump(tester);
    final gesture = await tester.startGesture(const Offset(84, 50));
    host.player.calls.clear();
    // Between two band columns, outside the 12 px hit width.
    await gesture.moveTo(const Offset(94, 50));
    await tester.pump();
    expect(
      host.player.calls.where((c) => c.startsWith("setEqBand 1")),
      isEmpty,
    );
    await gesture.up();
  });

  testWidgets("the curve follows an uneven EQ and a disabled one", (
    tester,
  ) async {
    await pump(tester);
    host.player
      ..eqBands = [0, 10, 20, 31, 40, 50, 63, 31, 15, 5]
      ..preamp = 10;
    host.changed();
    await tester.pump();
    host.player.eqEnabled = false;
    host.changed();
    await tester.pump();
    expect(find.byType(EqWindow), findsOneWidget);
  });

  group("windowshade", () {
    testWidgets("buttons work", (tester) async {
      await pump(tester, shade: true);
      await click(tester, 258, 7);
      await click(tester, 268, 7);
      expect(host.player.calls, ["eqShade"]);
      expect(host.calls, ["setOpen eq false"]);
    });

    testWidgets("the volume slider sets the volume", (tester) async {
      await pump(tester, shade: true);
      final gesture = await tester.startGesture(const Offset(61 + 48, 7));
      await tester.pump();
      expect(host.player.volume, 127);
      expect(host.songTitleOverride.value, "Volume: 49%");
      await gesture.moveTo(const Offset(61 + 96, 7));
      await tester.pump();
      expect(host.player.volume, 255);
      await gesture.up();
      await tester.pump();
      expect(host.songTitleOverride.value, isNull);
    });

    testWidgets("the speed slider snaps to the nearest speed", (
      tester,
    ) async {
      await pump(tester, shade: true);
      final gesture = await tester.startGesture(const Offset(163 + 1, 7));
      await tester.pump();
      expect(host.player.playbackSpeed, 0.5);
      expect(host.songTitleOverride.value, "Speed: 0.5x");
      await gesture.moveTo(const Offset(163 + 43, 7));
      await tester.pump();
      expect(host.player.playbackSpeed, 1.5);
      await gesture.up();
      await tester.pump();
      expect(host.songTitleOverride.value, isNull);
    });

    testWidgets("draws an inactive title bar", (tester) async {
      await tester.runAsync(() async => host = await makeHost());
      host.player.eqShade = true;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: WindowActivity(
            active: false,
            child: SkinButtonScope(child: EqWindow(host: host)),
          ),
        ),
      );
      expect(find.byType(EqWindow), findsOneWidget);
    });
  });
}
