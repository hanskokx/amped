import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:amped_video_cast/src/widgets/cast_device_row.dart";
import "package:cupertino_ui/cupertino_ui.dart" show CupertinoIcons;
import "package:dart_cast/dart_cast.dart";
import "package:flutter/services.dart";
import "package:flutter_svg/flutter_svg.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "fake_cast.dart";

class _Session extends CastSession {
  _Session(super.device);

  /// What the device says its level is as it is connected to.
  static double? level;

  @override
  Future<void> connect() async {
    await super.connect();
    if (level case final level?) updateVolume(level);
  }

  @override
  Future<void> loadMedia(CastMedia media) async {}
  @override
  Future<void> play() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> seek(Duration position) async {}
  @override
  Future<void> setVolume(double volume) async {}
  @override
  Future<void> setSubtitle(CastSubtitle? subtitle) async {}
  @override
  Future<void> disconnect() async {}
}

void main() {
  late FakeDiscovery discovery;
  late VideoCastController cast;
  late List<String> picked;
  late List<double> levels;

  VideoCastController build(List<CastDevice> devices) {
    discovery = FakeDiscovery(devices);
    return VideoCastController(
      service: CastService(
        discoveryProviders: [discovery],
        sessionFactory: _Session.new,
      ),
    );
  }

  setUp(() {
    picked = [];
    levels = [];
    _Session.level = 0.5;
    cast = build([device("1", "Living room")]);
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CastSheet(
            cast: cast,
            onCast: (target) async => picked.add(target.name),
            onVolume: levels.add,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 7));
  }

  Future<void> castToFirst(WidgetTester tester) async {
    cast.discover();
    await tester.pump(const Duration(seconds: 7));
    await cast.cast(
      cast.targets.first,
      "https://example.com/a.mp3",
      title: "T",
      from: Duration.zero,
      paused: false,
    );
  }

  testWidgets("opening searches once and lists what is found", (tester) async {
    await open(tester);

    expect(find.text("Cast to a device"), findsOneWidget);
    expect(find.text("Search again"), findsOneWidget);
    expect(find.text("Living room"), findsOneWidget);
    expect(discovery.scans, 1);
  });

  testWidgets("with nothing found it says so and searches no more", (
    tester,
  ) async {
    cast = build([]);

    await open(tester);

    expect(find.text("No devices found"), findsOneWidget);
    expect(discovery.scans, 1);
  });

  testWidgets("tapping a device casts to it", (tester) async {
    await open(tester);

    await tester.tap(find.text("Living room"));
    await tester.pump();

    expect(picked, ["Living room"]);
  });

  Future<void> openCasting(WidgetTester tester) async {
    await castToFirst(tester);
    await open(tester);
  }

  // A filled row draws its words twice, once over the fill.
  Finder row(String name) => find.ancestor(
    of: find.text(name).first,
    matching: find.byType(CastDeviceRow),
  );

  bool selected(WidgetTester tester, String name) =>
      tester.widget<CastDeviceRow>(row(name)).selected;

  testWidgets("This device is selected until something is cast", (
    tester,
  ) async {
    await open(tester);

    expect(selected(tester, "This device"), isTrue);
    expect(selected(tester, "Living room"), isFalse);
  });

  testWidgets("dragging the selected row changes the level by the distance", (
    tester,
  ) async {
    await openCasting(tester);
    final box = tester.getRect(row("Living room"));

    await tester.dragFrom(
      box.centerLeft + const Offset(20, 0),
      Offset(box.width / 4, 0),
    );

    expect(levels.last, closeTo(0.75, 0.05));
  });

  testWidgets("a tap or a vertical drag changes no level", (tester) async {
    await openCasting(tester);

    await tester.tapAt(tester.getCenter(row("Living room")));
    await tester.dragFrom(
      tester.getCenter(row("Living room")),
      const Offset(0, -80),
    );
    await tester.pump();

    expect(levels, isEmpty);
  });

  testWidgets("a slanted drag down the list changes no level", (tester) async {
    await openCasting(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(row("Living room")),
    );

    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(4, 12));
    }
    await gesture.up();

    expect(levels, isEmpty);
  });

  testWidgets("a cast ending mid drag leaves no fill behind", (tester) async {
    await openCasting(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(row("Living room")),
    );
    await gesture.moveBy(const Offset(60, 0));
    await tester.pump();

    await tester.runAsync(cast.stop);
    await tester.pump();
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 50));

    expect(
      find.descendant(
        of: row("Living room"),
        matching: find.byType(ClipRect),
      ),
      findsNothing,
    );
  });

  testWidgets("the arrow keys move it by 5%", (tester) async {
    await openCasting(tester);
    await tester.tapAt(tester.getCenter(row("Living room")));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);

    expect(levels.single, closeTo(0.55, 0.001));
  });

  testWidgets("a screen reader has a slider", (tester) async {
    final handle = tester.ensureSemantics();
    await openCasting(tester);

    expect(
      tester.getSemantics(find.bySemanticsLabel("Living room volume")),
      isSemantics(isSlider: true, value: "50%"),
    );
    handle.dispose();
  });

  testWidgets("with no level there is no fill and no drag", (tester) async {
    _Session.level = null;
    await openCasting(tester);

    await tester.drag(row("Living room"), const Offset(100, 0));

    expect(tester.widget<CastDeviceRow>(row("Living room")).level, isNull);
    expect(levels, isEmpty);
  });

  testWidgets("other devices stay listed while casting", (tester) async {
    cast = build([device("1", "Living room"), device("2", "Kitchen")]);
    await openCasting(tester);

    await tester.tap(row("Kitchen"));

    expect(picked, ["Kitchen"]);
  });

  testWidgets("choosing This device stops the cast", (tester) async {
    await openCasting(tester);

    await tester.tap(row("This device"));
    await tester.pump(const Duration(milliseconds: 50));

    expect(cast.active, isFalse);
  });

  testWidgets("opening during a cast offers to stop it, and searches", (
    tester,
  ) async {
    await openCasting(tester);

    expect(find.text("Casting"), findsOneWidget);
    expect(find.text("Playing now"), findsWidgets);
    expect(find.text("Closing this keeps casting."), findsOneWidget);
    expect(find.widgetWithText(FilledButton, "Stop casting"), findsOneWidget);
    expect(discovery.scans, 2);
  });

  testWidgets("large text fits in the rows", (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    // An overflow fails the test by itself.
    await openCasting(tester);

    expect(tester.getSize(row("Living room")).height, greaterThan(52));
  });

  testWidgets("devices have icons for what they are", (tester) async {
    cast = build([
      device("1", "Stereo", metadata: {"ca": "2052"}),
      device("2", "Desk", protocol: CastProtocol.fcast),
    ]);
    await open(tester);

    expect(
      find.descendant(of: row("Stereo"), matching: find.byIcon(Icons.speaker)),
      findsOneWidget,
    );
    final logo = tester.widget<SvgPicture>(
      find.descendant(of: row("Desk"), matching: find.byType(SvgPicture)),
    );
    // One color, the row's, so it reads in either theme.
    expect(logo.colorFilter, isNotNull);
    expect(find.text("FCast"), findsOneWidget);
  });

  testWidgets("what plays is above the divider", (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CastSheet(
            cast: cast,
            onCast: (target) async {},
            onVolume: levels.add,
            header: const Text("Some song"),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 7));

    expect(
      tester.getBottomLeft(find.text("Some song")).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.byType(Divider)).dy),
    );
  });

  testWidgets("Stop casting is a button easy to hit", (tester) async {
    await openCasting(tester);

    expect(
      tester.getSize(find.byType(FilledButton)).height,
      greaterThanOrEqualTo(52),
    );
  });

  testWidgets("it is drawn in the platform's look", (tester) async {
    await castToFirst(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: PlatformLookScope(
          look: PlatformLook.drawnGlass,
          child: Scaffold(
            body: CastSheet(
              cast: cast,
              onCast: (target) async {},
              onVolume: levels.add,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 7));

    expect(find.byType(PlatformFilledButton), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.tv), findsWidgets);
    expect(
      find.widgetWithText(PlatformTextButton, "Search again"),
      findsOneWidget,
    );
  });

  testWidgets("a paused cast says so", (tester) async {
    await castToFirst(tester);
    cast.setPaused(true);

    await open(tester);

    expect(find.text("Paused"), findsWidgets);
    expect(find.text("Playing now"), findsNothing);
  });

  testWidgets("Stop casting ends the cast and lists devices again", (
    tester,
  ) async {
    await castToFirst(tester);
    await open(tester);

    await tester.tap(find.text("Stop casting"));
    await tester.pump();

    expect(cast.active, isFalse);
    expect(find.text("Cast to a device"), findsOneWidget);
  });

  test("a failure has words of its own", () {
    expect(
      castFailureText(const Locale("en"), CastFailure.unsupported),
      "This kind of file can't be cast",
    );
    expect(
      castFailureText(const Locale("en"), CastFailure.failed),
      "Couldn't cast to the device",
    );
  });
}
