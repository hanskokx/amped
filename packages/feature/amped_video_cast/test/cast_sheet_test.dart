import "package:amped_video_cast/amped_video_cast.dart";
import "package:dart_cast/dart_cast.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "fake_cast.dart";

class _Session extends CastSession {
  _Session(super.device);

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
    cast = build([device("1", "Living room")]);
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CastSheet(
            cast: cast,
            onCast: (target) async => picked.add(target.name),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 7));
  }

  testWidgets("opening searches once and lists what is found", (tester) async {
    await open(tester);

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

  testWidgets("opening during a cast offers to stop it", (tester) async {
    cast.discover();
    await tester.pump(const Duration(seconds: 7));
    await cast.cast(
      cast.targets.first,
      "https://example.com/a.mp3",
      title: "T",
      from: Duration.zero,
      volume: 1,
      paused: false,
    );

    await open(tester);

    expect(find.text("Stop casting"), findsOneWidget);
    expect(discovery.scans, 1);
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
