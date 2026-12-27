import "package:amped/src/mobile/cast_sheet_header.dart";
import "package:amped/src/mobile/mobile_player_screen.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:dart_cast/dart_cast.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart" show BottomSheet;

import "mobile_harness.dart";

/// A search that finds nothing.
class _NoDevices implements DeviceDiscoveryProvider {
  @override
  CastProtocol get protocol => CastProtocol.chromecast;

  @override
  Stream<List<CastDevice>> startDiscovery({
    Duration timeout = const Duration(seconds: 5),
  }) => const Stream.empty();

  @override
  void stopDiscovery() {}

  @override
  void dispose() {}
}

VideoCastController _silentCast() => VideoCastController(
  service: CastService(
    discoveryProviders: [_NoDevices()],
    sessionFactory: (device) => throw StateError("no devices here"),
  ),
);

void main() {
  late MobileHarness h;
  late VideoCastController cast;

  Future<void> start(
    WidgetTester tester, {
    bool airPlay = false,
    bool webOS = false,
  }) async {
    cast = _silentCast();
    h = (await tester.runAsync(
      () => MobileHarness.start(airPlay: airPlay, cast: cast, webOS: webOS),
    ))!;
    addTearDown(() => tester.runAsync(h.stop));
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(h.app(MobilePlayerScreen(shell: h.shell)));
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 7));
  }

  List<String> labels() => [
    for (final entry in h.shell.menus.mainMenu()) entry.label,
  ];

  void select(String label) => h.shell.menus
      .mainMenu()
      .singleWhere((entry) => entry.label == label)
      .onSelected!();

  Future<void> play(WidgetTester tester, String name) async {
    await tester.runAsync(
      () => h.player.playlist.add(["${h.dir.path}/$name"]),
    );
    h.player.playlist.setCurrent(0);
    h.player.playing = true;
  }

  testWidgets("Android offers Cast with a track a device can play", (
    tester,
  ) async {
    await start(tester);
    expect(identical(h.player.cast, cast), isTrue);
    expect(h.player.castFollow, isNotNull);
    expect(labels(), isNot(contains("Cast")));

    await play(tester, "a.mp3");

    expect(labels(), contains("Cast"));
    await settle(tester);
  });

  testWidgets("webOS offers no Cast, having no way to find devices", (
    tester,
  ) async {
    await start(tester, webOS: true);
    expect(h.shell.chromecast, isNull);
    expect(h.player.cast, isNull);
    expect(h.shell.casting.value, isFalse);

    await play(tester, "a.mp3");

    expect(labels(), isNot(contains("Cast")));
    await settle(tester);
  });

  testWidgets("Cast opens the device list", (tester) async {
    await start(tester);
    await play(tester, "a.mp3");

    select("Cast");
    await settle(tester);

    expect(find.byType(CastSheet), findsOneWidget);
    expect(
      tester.widget<BottomSheet>(find.byType(BottomSheet)).showDragHandle,
      isTrue,
    );
    expect(find.text("No devices found"), findsOneWidget);
  });

  testWidgets("the sheet says what plays", (tester) async {
    await start(tester);
    await play(tester, "a.mp3");

    select("Cast");
    await settle(tester);

    final entry = h.player.playlist.currentEntry!;
    expect(
      find.descendant(
        of: find.byType(CastSheetHeader),
        matching: find.text(entry.trackTitle ?? entry.playingTitle),
      ),
      findsOneWidget,
    );
  });

  testWidgets("a failure with the list closed is said at the bottom", (
    tester,
  ) async {
    await start(tester);

    cast.failed();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text("Couldn't cast to the device"), findsOneWidget);
    await settle(tester);
  });

  testWidgets("an iPhone offers AirPlay and Cast", (tester) async {
    await start(tester, airPlay: true);
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel("amped/device"),
      (call) async {
        calls.add(call.method);
        return true;
      },
    );
    await play(tester, "a.mp3");

    expect(identical(h.player.cast, cast), isTrue);
    expect(labels(), containsAll(["AirPlay", "Cast"]));
    select("AirPlay");
    await settle(tester);

    expect(calls, contains("showRoutePicker"));
  });

  testWidgets("an AirPlay list that doesn't open is said at the bottom", (
    tester,
  ) async {
    await start(tester, airPlay: true);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel("amped/device"),
      (call) async => call.method == "showRoutePicker" ? false : null,
    );

    select("AirPlay");
    await tester.pump(const Duration(milliseconds: 500));

    expect(
      find.text(h.shell.localizations.mobileAirPlayUnavailable),
      findsOneWidget,
    );
    await settle(tester);
  });
}
