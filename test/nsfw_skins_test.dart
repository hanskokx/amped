import "dart:async";
import "dart:convert";

import "package:amped/src/features/preferences/screens/pages/skin_browser_page.dart";
import "package:amped/src/features/preferences/screens/pages/skins_pages.dart";
import "package:amped/src/mobile/device_bridge.dart";
import "package:amped/src/skin/nsfw_cover.dart";
import "package:amped/src/skin/nsfw_skins.dart";
import "package:amped/src/skin/webamp_skin_library.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences/shared_preferences.dart";

/// A one pixel picture, standing in for every screenshot: the tests never
/// load a real one.
final _pixel = base64Decode(
  "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAF"
  "BQIAX8jx0gAAAABJRU5ErkJggg==",
);

WebampSkin _skin(String name, {bool nsfw = false}) => WebampSkin(
  md5: name,
  fileName: "$name.wsz",
  screenshotUrl: "https://example.test/$name.png",
  downloadUrl: "https://example.test/$name.wsz",
  nsfw: nsfw,
);

class _Library extends WebampSkinLibrary {
  _Library(this.skins);

  final List<WebampSkin> skins;
  final List<String> screenshots = [];

  @override
  Future<WebampSkinPage> browse({String query = "", int offset = 0}) async =>
      WebampSkinPage(skins.sublist(offset), skins.length);

  @override
  Future<Uint8List> screenshot(WebampSkin skin) async {
    screenshots.add(skin.md5);
    return _pixel;
  }

  @override
  Future<Uint8List> download(WebampSkin skin) async => Uint8List(1);
}

AgeRangeQuery _answers(Map<String, Object?> reply) =>
    () async => reply;

const _adult = {"status": "shared", "lower": 18};
const _minor = {"status": "shared", "upper": 17};

/// Every picture on screen, as whether it is blurred.
List<bool> _blurred(WidgetTester tester) => [
  for (final image in find.byType(Image).evaluate())
    tester
        .widgetList<ImageFiltered>(
          find.ancestor(
            of: find.byElementPredicate((e) => e == image),
            matching: find.byType(ImageFiltered),
          ),
        )
        .any((filter) => filter.enabled),
];

Widget _app(Widget body) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: body),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group("what the system's reply says", () {
    final cases = <String, (Map<String, Object?>?, AgeSignal)>{
      // Apple, asked with one gate at 18.
      "below the gate": (_minor, AgeSignal.minor),
      "at or above the gate": (_adult, AgeSignal.adult),
      // Google's default ranges.
      "0 to 12": (
        {"status": "shared", "lower": 0, "upper": 12},
        AgeSignal.minor,
      ),
      "16 to 17": (
        {"status": "shared", "lower": 16, "upper": 17},
        AgeSignal.minor,
      ),
      "18 and over": (
        {"status": "shared", "lower": 18, "upper": null},
        AgeSignal.adult,
      ),
      // A region's or the console's own ranges may not meet at 18.
      "16 and over": ({"status": "shared", "lower": 16}, AgeSignal.unknown),
      "16 to 20": (
        {"status": "shared", "lower": 16, "upper": 20},
        AgeSignal.unknown,
      ),
      "shared without ages": ({"status": "shared"}, AgeSignal.unknown),
      "declined": ({"status": "declined"}, AgeSignal.unknown),
      "unverified": ({"status": "unverified"}, AgeSignal.unknown),
      "unavailable": ({"status": "unavailable"}, AgeSignal.unknown),
      "an error": ({"status": "error"}, AgeSignal.unknown),
      "no reply": (null, AgeSignal.unknown),
      "ages on a declined reply": (
        {"status": "declined", "upper": 12},
        AgeSignal.unknown,
      ),
    };
    for (final MapEntry(:key, value: (reply, signal)) in cases.entries) {
      test(key, () => expect(ageSignalOf(reply), signal));
    }
  });

  group("the age check", () {
    test("is not waited for where there is no signal", () {
      final nsfw = NsfwSkins();
      expect(nsfw.signal, AgeSignal.unknown);
      expect(nsfw.withheld, isFalse);
    });

    test("withholds NSFW skins until the system answers", () async {
      final reply = Completer<Map<String, Object?>>();
      var asked = 0;
      final nsfw = NsfwSkins(
        query: () {
          asked++;
          return reply.future;
        },
      );
      expect(asked, 0, reason: "asking can prompt, so it waits for a need");
      expect(nsfw.withheld, isTrue);
      final first = nsfw.checkAge();
      final second = nsfw.checkAge();
      reply.complete(_adult);
      await Future.wait([first, second]);
      expect(asked, 1);
      expect(nsfw.withheld, isFalse);
    });

    test("a minor stays withheld whatever the blur setting", () async {
      final nsfw = NsfwSkins(query: _answers(_minor));
      await nsfw.setBlur(false);
      await nsfw.checkAge();
      expect(nsfw.underAge, isTrue);
      expect(nsfw.withheld, isTrue);
    });

    for (final status in ["declined", "unavailable", "shared"]) {
      test("asks once after '$status'", () async {
        var asked = 0;
        final nsfw = NsfwSkins(
          query: () async {
            asked++;
            return {"status": status};
          },
        );
        await nsfw.checkAge();
        await nsfw.checkAge();
        expect(asked, 1);
      });
    }

    for (final status in ["error", "unverified"]) {
      test("asks again after '$status'", () async {
        final replies = [
          {"status": status},
          _minor,
        ];
        final nsfw = NsfwSkins(query: () async => replies.removeAt(0));
        await nsfw.checkAge();
        expect(nsfw.signal, AgeSignal.unknown);
        expect(nsfw.withheld, isFalse);
        await nsfw.checkAge();
        expect(nsfw.underAge, isTrue);
      });
    }

    test("a failing system is no signal", () async {
      final nsfw = NsfwSkins(
        query: () async => throw PlatformException(code: "boom"),
      );
      await nsfw.checkAge();
      expect(nsfw.signal, AgeSignal.unknown);
    });

    testWidgets("goes over the device channel", (tester) async {
      const channel = MethodChannel("amped/device");
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        calls.add(call.method);
        return _minor;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      final nsfw = NsfwSkins(query: DeviceBridge().ageRange);
      await nsfw.checkAge();
      expect(calls, ["ageRange"]);
      expect(nsfw.underAge, isTrue);
    });
  });

  group("the blur setting", () {
    test("is on by default", () => expect(NsfwSkins().blur, isTrue));

    test("is kept", () async {
      await NsfwSkins().setBlur(false);
      final next = NsfwSkins();
      expect(next.blur, isTrue, reason: "blurred until the choice is read");
      await pumpEventQueue();
      expect(next.blur, isFalse);
    });

    test("a reveal lasts the run, until the switch is used", () async {
      final nsfw = NsfwSkins()..reveal();
      expect(nsfw.blur, isFalse);
      final next = NsfwSkins();
      await pumpEventQueue();
      expect(next.blur, isTrue, reason: "a reveal is never saved");
      await nsfw.setBlur(true);
      expect(nsfw.blur, isTrue);
    });

    testWidgets("has a switch in the preferences", (tester) async {
      final nsfw = NsfwSkins();
      await tester.pumpWidget(_app(BlurNsfwSkinsTile(nsfw: nsfw)));
      expect(find.text("Blur NSFW skins in online browser"), findsOneWidget);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue,
      );
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(nsfw.blur, isFalse);
    });

    testWidgets("is locked on for a minor", (tester) async {
      final nsfw = NsfwSkins(query: _answers(_minor));
      await nsfw.setBlur(false);
      await nsfw.checkAge();
      await tester.pumpWidget(_app(BlurNsfwSkinsTile(nsfw: nsfw)));
      final tile = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
      expect(tile.value, isTrue);
      expect(tile.onChanged, isNull);
      expect(find.textContaining("under 18"), findsOneWidget);
    });
  });

  group("the online browser", () {
    late _Library library;
    late List<bool> installedAsNsfw;

    setUp(() {
      library = _Library([_skin("Safe"), _skin("Risky", nsfw: true)]);
      installedAsNsfw = [];
    });

    Future<void> pump(
      WidgetTester tester,
      NsfwSkins nsfw, {
      bool handheld = false,
    }) async {
      tester.view.physicalSize = const Size(1000, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(
          SkinBrowserPage(
            library: library,
            nsfw: nsfw,
            handheld: handheld,
            install: (bytes, {name, fileName, nsfw = false}) async {
              installedAsNsfw.add(nsfw);
              throw UnimplementedError();
            },
          ),
        ),
      );
    }

    for (final handheld in [false, true]) {
      testWidgets(
        "blurs an NSFW skin from its first frame (handheld: $handheld)",
        (tester) async {
          await pump(tester, NsfwSkins(), handheld: handheld);
          // Frame by frame, no picture under a cover is ever bare.
          var covered = 0;
          for (var frame = 0; frame < 5; frame++) {
            await tester.pump();
            final pictures = find.descendant(
              of: find.byType(NsfwCover),
              matching: find.byType(Image),
            );
            for (final picture in pictures.evaluate()) {
              covered++;
              final filter = tester.widget<ImageFiltered>(
                find.ancestor(
                  of: find.byElementPredicate((e) => e == picture),
                  matching: find.byType(ImageFiltered),
                ),
              );
              expect(filter.enabled, isTrue);
            }
          }
          expect(covered, greaterThan(0));
          await tester.pumpAndSettle();
          expect(_blurred(tester), [false, true]);
          expect(find.byType(NsfwBadge), findsOneWidget);
          expect(find.text("NSFW"), findsOneWidget);
          expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
        },
      );
    }

    testWidgets("blurs the large preview too", (tester) async {
      await pump(tester, NsfwSkins());
      await tester.pumpAndSettle();
      await tester.tap(find.text("Safe"));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      final dialog = find.byType(Dialog);
      final filter = find.descendant(
        of: dialog,
        matching: find.byType(ImageFiltered),
      );
      expect(tester.widget<ImageFiltered>(filter).enabled, isTrue);
      expect(
        find.descendant(of: dialog, matching: find.text("Flagged as NSFW")),
        findsOneWidget,
      );
    });

    for (final (size, handheld) in [
      (const Size(1000, 800), false),
      (const Size(360, 640), true),
      (const Size(640, 320), true),
    ]) {
      testWidgets("the large preview offers to show them, at $size", (
        tester,
      ) async {
        library = _Library([_skin("Risky", nsfw: true), _skin("Safe")]);
        final nsfw = NsfwSkins();
        await pump(tester, nsfw, handheld: handheld);
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(find.text("Show NSFW skins"), findsNothing);
        await tester.tap(find.text("Risky"));
        await tester.pumpAndSettle();
        expect(find.text("Flagged as NSFW"), findsOneWidget);
        expect(find.textContaining("may contain nudity"), findsOneWidget);
        expect(find.text("Until you quit Amped"), findsOneWidget);

        await tester.tap(find.text("Show NSFW skins"));
        await tester.pumpAndSettle();
        expect(find.text("Flagged as NSFW"), findsNothing);
        expect(_blurred(tester), everyElement(isFalse));
        expect(nsfw.blur, isFalse);
        expect(nsfw.blurSetting, isTrue, reason: "the setting is left alone");

        // The keys still step through the previews.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: find.byType(Dialog), matching: find.text("Safe")),
          findsOneWidget,
        );
      });
    }

    testWidgets("has no such offer for a safe skin", (tester) async {
      await pump(tester, NsfwSkins());
      await tester.pumpAndSettle();
      await tester.tap(find.text("Safe"));
      await tester.pumpAndSettle();
      expect(find.text("Show NSFW skins"), findsNothing);
    });

    testWidgets("shows it sharp once blurring is turned off", (tester) async {
      final nsfw = NsfwSkins();
      await pump(tester, nsfw);
      await tester.pumpAndSettle();
      await nsfw.setBlur(false);
      await tester.pumpAndSettle();
      expect(_blurred(tester), [false, false]);
      expect(find.byType(NsfwBadge), findsNothing);
    });

    testWidgets("leaves it out for a minor, even unblurred", (tester) async {
      final nsfw = NsfwSkins(query: _answers(_minor));
      await nsfw.setBlur(false);
      await pump(tester, nsfw);
      await tester.pumpAndSettle();
      expect(find.text("Safe"), findsOneWidget);
      expect(find.text("Risky"), findsNothing);
      expect(library.screenshots, ["Safe"]);
    });

    testWidgets("the large preview skips a minor's NSFW skins", (
      tester,
    ) async {
      library = _Library([
        _skin("Safe"),
        _skin("Risky", nsfw: true),
        _skin("Other"),
      ]);
      await pump(tester, NsfwSkins(query: _answers(_minor)));
      await tester.pumpAndSettle();
      await tester.tap(find.text("Safe"));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: find.byType(Dialog), matching: find.text("Other")),
        findsOneWidget,
      );
    });

    for (final (name, reply) in [
      ("an adult", _adult),
      ("a declined request", {"status": "declined"}),
      ("an unsupported system", {"status": "unavailable"}),
      ("an error", {"status": "error"}),
    ]) {
      testWidgets("shows it blurred after $name", (tester) async {
        await pump(tester, NsfwSkins(query: _answers(reply)));
        await tester.pumpAndSettle();
        expect(find.text("Risky"), findsOneWidget);
        expect(_blurred(tester), [false, true]);
      });
    }

    testWidgets("holds it back while the system is asked", (tester) async {
      final reply = Completer<Map<String, Object?>>();
      await pump(tester, NsfwSkins(query: () => reply.future));
      await tester.pumpAndSettle();
      expect(find.text("Safe"), findsOneWidget);
      expect(find.text("Risky"), findsNothing);
      expect(library.screenshots, ["Safe"]);
      reply.complete(_adult);
      await tester.pumpAndSettle();
      expect(find.text("Risky"), findsOneWidget);
    });

    testWidgets("doesn't ask when nothing is NSFW", (tester) async {
      library = _Library([_skin("Safe")]);
      var asked = 0;
      await pump(
        tester,
        NsfwSkins(
          query: () async {
            asked++;
            return _adult;
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(asked, 0);
    });

    testWidgets("installs it as NSFW", (tester) async {
      await pump(tester, NsfwSkins(), handheld: true);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.download).last);
      await tester.pumpAndSettle();
      expect(installedAsNsfw, [true]);
    });
  });

  group("the cover of an installed skin", () {
    Future<void> pump(WidgetTester tester, NsfwSkins nsfw) => tester.pumpWidget(
      _app(
        SizedBox(
          width: 72,
          height: 56,
          child: NsfwCover(
            nsfw: nsfw,
            compact: true,
            child: Image.memory(_pixel),
          ),
        ),
      ),
    );

    testWidgets("is blurred, with the badge's icon alone", (tester) async {
      await pump(tester, NsfwSkins());
      expect(_blurred(tester), [true]);
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
      expect(find.text("NSFW"), findsNothing);
    });

    testWidgets("builds no preview for a minor or while asking", (
      tester,
    ) async {
      final reply = Completer<Map<String, Object?>>();
      await pump(tester, NsfwSkins(query: () => reply.future));
      expect(find.byType(Image), findsNothing);
      reply.complete(_minor);
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsNothing);
      expect(find.byType(NsfwBadge), findsOneWidget);
    });
  });
}
