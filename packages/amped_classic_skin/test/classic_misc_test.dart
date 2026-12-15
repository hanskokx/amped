import "dart:typed_data";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_skin/amped_skin.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "support/fakes.dart";

void main() {
  group("ClassicVisView", () {
    late FakeHost host;

    Future<void> pump(WidgetTester tester, {bool shade = false}) async {
      await tester.runAsync(() async => host = await makeHost());
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ClassicVisView(
            player: host.player,
            colors: host.skin!.visColors,
            windowShade: shade,
          ),
        ),
      );
    }

    // Lets the worker answer, in real time.
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    testWidgets("starts and stops the visualization with the view", (
      tester,
    ) async {
      await pump(tester);
      expect(host.player.visCalls, ["startVis"]);
      await tester.pumpWidget(const SizedBox());
      expect(host.player.visCalls, ["startVis", "stopVis"]);
    });

    testWidgets("is blank while stopped", (tester) async {
      await pump(tester);
      await settle(tester);
      expect(
        tester.widget<CustomPaint>(find.byType(CustomPaint)).painter,
        isNull,
      );
    });

    testWidgets("draws a picture while playing, keeps it paused, then blanks", (
      tester,
    ) async {
      await pump(tester);
      host.player
        ..playing = true
        ..visualizationSamples = (
          Float32List.fromList(List.generate(1024, (i) => (i % 64) / 64)),
          Float32List.fromList(List.generate(1024, (i) => (i % 32) / 32)),
        );
      await settle(tester);
      expect(
        tester.widget<CustomPaint>(find.byType(CustomPaint)).painter,
        isNotNull,
      );
      host.player.paused = true;
      await settle(tester);
      expect(
        tester.widget<CustomPaint>(find.byType(CustomPaint)).painter,
        isNotNull,
      );
      host.player
        ..playing = false
        ..paused = false;
      await settle(tester);
      expect(
        tester.widget<CustomPaint>(find.byType(CustomPaint)).painter,
        isNull,
      );
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
      await tester.pump(const Duration(seconds: 10));
      await settle(tester);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets("draws in windowshade size too", (tester) async {
      await pump(tester, shade: true);
      host.player.playing = true;
      await settle(tester);
      expect(
        tester.widget<CustomPaint>(find.byType(CustomPaint)).size,
        const Size(38, 5),
      );
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
      await tester.pump(const Duration(seconds: 10));
      await settle(tester);
      await tester.pump(const Duration(seconds: 10));
    });
  });

  group("ClassicSkin", () {
    test(
      "is a bitmap skin with its own notifier and the data's size",
      () async {
        final data = await loadBaseSkin();
        final skin = ClassicSkin(const SkinInfo(name: "Test"), data);
        expect(skin.data, same(data));
        expect(skin.hasModernLook(SkinWindow.main), isFalse);
        expect(skin.ownsNotifier, isTrue);
        expect(skin.mainSize, const Size(275, 116));
      },
    );

    test("shapes a window from its region", () {
      const polygon = [Offset(0, 0), Offset(10, 0), Offset(10, 10)];
      final data = ClassicSkinData(
        name: "shaped",
        images: const {},
        regions: const {
          "main": SkinRegion([polygon]),
        },
      );
      final skin = ClassicSkin(const SkinInfo(name: "Shaped"), data);
      expect(skin.shape(SkinWindow.main), [polygon]);
      expect(skin.shape(SkinWindow.eq), isNull);
      expect(skin.shape(SkinWindow.pl), isNull);
    });
  });

  group("ClassicSkinData", () {
    test("copyWith replaces only what it is given", () async {
      final data = await loadBaseSkin();
      final copy = data.copyWith(
        name: "Other",
        overlay: true,
        numbersExtended: true,
        useGenNums: true,
        hasOwnGen: true,
        hints: const SkinHints({"mainwinwidth": 300, "mainwinheight": 120}),
        visColors: const [1, 2],
        regions: const {},
        regionPaths: const {},
        cursors: const {},
        images: data.images,
        pledit: data.pledit.copyWith(fontName: "Mono"),
        artworkAccent: const Color(0xFF123456),
        textPalette: data.textPalette,
      );
      expect(copy.name, "Other");
      expect(copy.overlay, isTrue);
      expect(copy.numbersExtended, isTrue);
      expect(copy.useGenNums, isTrue);
      expect(copy.hasOwnGen, isTrue);
      expect(copy.mainSize, const Size(300, 120));
      expect(copy.visColors, [1, 2]);
      expect(copy.pledit.fontName, "Mono");
      expect(copy.artworkAccent, const Color(0xFF123456));
      final same = data.copyWith();
      expect(same.name, data.name);
      expect(same.images, data.images);
      expect(same.overlay, data.overlay);
    });

    test("PlEditConfig copyWith replaces each color", () async {
      final base = (await loadBaseSkin()).pledit;
      final copy = base.copyWith(
        normal: const Color(0xFF000001),
        current: const Color(0xFF000002),
        normalBg: const Color(0xFF000003),
        selectedBg: const Color(0xFF000004),
        mbFg: const Color(0xFF000005),
        mbBg: const Color(0xFF000006),
        useGenNums: true,
      );
      expect(copy.normal, const Color(0xFF000001));
      expect(copy.current, const Color(0xFF000002));
      expect(copy.normalBg, const Color(0xFF000003));
      expect(copy.selectedBg, const Color(0xFF000004));
      expect(copy.mbFg, const Color(0xFF000005));
      expect(copy.mbBg, const Color(0xFF000006));
      expect(copy.useGenNums, isTrue);
      expect(copy.fontName, base.fontName);
    });

    test("a region becomes a closed path, skipping empty polygons", () {
      const region = SkinRegion([
        [Offset(0, 0), Offset(4, 0), Offset(4, 4)],
        [],
      ]);
      final path = region.toPath()!;
      expect(path.getBounds(), const Rect.fromLTWH(0, 0, 4, 4));
      expect(const SkinRegion([]).toPath(), isNull);
    });

    test("region looks a path up by key", () {
      final path = Path()..addRect(const Rect.fromLTWH(0, 0, 1, 1));
      final data = ClassicSkinData(
        name: "r",
        images: const {},
        regionPaths: {"main": path},
      );
      expect(data.region("main"), same(path));
      expect(data.region("eq"), isNull);
    });

    test("hints read values, flags and points case-insensitively", () {
      const hints = SkinHints({
        "mainwinx": 5,
        "mainwiny": 6,
        "flag": 0,
        "on": 2,
      });
      expect(hints.isEmpty, isFalse);
      expect(const SkinHints().isEmpty, isTrue);
      expect(hints.value("MainWinX", 1), 5);
      expect(hints.value("missing", 9), 9);
      expect(hints.flag("flag", fallback: true), isFalse);
      expect(hints.flag("On", fallback: false), isTrue);
      expect(hints.flag("missing", fallback: true), isTrue);
      expect(hints.point("mainwin", Offset.zero), const Offset(5, 6));
      expect(hints.point("other", const Offset(1, 2)), const Offset(1, 2));
    });
  });

  group("host helpers", () {
    test("each window has its own default cursor", () {
      expect(
        classicWindowCursor(SkinWindow.main, shaded: false),
        SkinCursor.normal,
      );
      expect(
        classicWindowCursor(SkinWindow.main, shaded: true),
        SkinCursor.wsNormal,
      );
      expect(
        classicWindowCursor(SkinWindow.eq, shaded: false),
        SkinCursor.eqNormal,
      );
      expect(
        classicWindowCursor(SkinWindow.pl, shaded: false),
        SkinCursor.plNormal,
      );
      expect(
        classicWindowCursor(SkinWindow.pl, shaded: true),
        SkinCursor.plWsNormal,
      );
      expect(
        classicWindowCursor(SkinWindow.video, shaded: false),
        SkinCursor.normal,
      );
    });

    test("speeds read as short labels", () {
      expect(speedLabel(1), "1");
      expect(speedLabel(1.25), "1.25");
      expect(speedLabel(0.5), "0.5");
    });

    testWidgets("WindowActivity and ClassicHandheld are found from below", (
      tester,
    ) async {
      late bool active, handheld, outsideActive, outsideHandheld;
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            outsideActive = WindowActivity.of(context);
            outsideHandheld = ClassicHandheld.of(context);
            return WindowActivity(
              active: false,
              child: ClassicHandheld(
                child: Builder(
                  builder: (context) {
                    active = WindowActivity.of(context);
                    handheld = ClassicHandheld.of(context);
                    return const SizedBox();
                  },
                ),
              ),
            );
          },
        ),
      );
      expect(outsideActive, isTrue);
      expect(outsideHandheld, isFalse);
      expect(active, isFalse);
      expect(handheld, isTrue);
    });

    testWidgets("changing the activity rebuilds what depends on it", (
      tester,
    ) async {
      final seen = <bool>[];
      Widget build(bool active) => WindowActivity(
        active: active,
        child: Builder(
          builder: (context) {
            seen.add(WindowActivity.of(context));
            return const SizedBox();
          },
        ),
      );
      await tester.pumpWidget(build(true));
      await tester.pumpWidget(build(false));
      expect(seen, [true, false]);
    });
  });
}
