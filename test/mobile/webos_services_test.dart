import "dart:convert";

import "package:amped/src/mobile/webos_bus.dart";
import "package:amped/src/mobile/webos_notifications.dart";
import "package:amped/src/mobile/webos_volume_controller.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

const _channel = "flutter_webos/bus";

/// webOS's service bus, answering as its audio service does.
class _Bus {
  final List<({int id, bool subscribe, String uri, Object? args})> asked = [];
  int volume = 47;
  bool refuses = false;

  TestDefaultBinaryMessenger get _messenger =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  void install() {
    _messenger.setMockMessageHandler(_channel, (message) async {
      final lines = utf8.decode(Uint8List.sublistView(message!)).split("\n");
      final request = (
        id: int.parse(lines[0]),
        subscribe: lines[1] == "1",
        uri: lines[2],
        args: jsonDecode(lines[3]),
      );
      asked.add(request);
      final args = request.args! as Map<String, Object?>;
      if (request.uri.endsWith("/setVolume")) volume = args["volume"]! as int;
      await reply(request.id, {
        "returnValue": !refuses,
        "volume": volume,
        "errorText": ?(refuses ? "no" : null),
      });
      return ByteData(2);
    });
    addTearDown(() => _messenger.setMockMessageHandler(_channel, null));
  }

  Future<void> reply(int id, Map<String, Object?> answer) =>
      _messenger.handlePlatformMessage(
        _channel,
        ByteData.sublistView(utf8.encode("$id\n${jsonEncode(answer)}")),
        null,
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("a call gets its own answer", () async {
    final bus = _Bus()..install();

    final answer = await WebOSBus().call("palm://a/b", {"x": 1});

    expect(answer["volume"], 47);
    expect(bus.asked.single.subscribe, isFalse);
    expect(bus.asked.single.args, {"x": 1});
  });

  test("without a bus, a call says nothing is there", () {
    expect(
      WebOSBus().call("palm://a/b"),
      throwsA(isA<MissingPluginException>()),
    );
  });

  test("a subscription keeps hearing", () async {
    final bus = _Bus()..install();
    final heard = <Object?>[];
    final subscription = WebOSBus()
        .subscribe("palm://a/b")
        .listen((answer) => heard.add(answer["volume"]));
    addTearDown(subscription.cancel);
    await pumpEventQueue();

    await bus.reply(bus.asked.single.id, {"volume": 12});
    await pumpEventQueue();

    expect(heard, [47, 12]);
    expect(bus.asked.single.args, {"subscribe": true});
  });

  test("the volume is webOS's media volume, 0 to 100", () async {
    final bus = _Bus()..install();
    final controller = WebOSVolumeController(WebOSBus());

    expect(await controller.getVolume(), 0.47);
    await controller.setVolume(0.254);

    expect(bus.volume, 25);
    expect(bus.asked.last.uri, "palm://com.palm.audio/media/setVolume");
  });

  test("the slider follows the system, and the keys go to it", () async {
    final bus = _Bus()..install();
    final controller = WebOSVolumeController(WebOSBus());
    final levels = <double>[];

    controller.addListener(levels.add);
    await pumpEventQueue();
    final status = bus.asked.firstWhere((a) => a.uri.endsWith("media/status"));
    await bus.reply(status.id, {"volume": 80, "action": "changed"});
    await pumpEventQueue();

    expect(levels, [0.47, 0.8]);
    expect(
      bus.asked.map((a) => a.uri),
      contains("palm://com.palm.audio/media/lockVolumeKeys"),
    );
    await controller.removeListener();
  });

  test("a system that refuses has no volume to give", () {
    _Bus()
      ..install()
      ..refuses = true;

    expect(
      WebOSVolumeController(WebOSBus()).getVolume(),
      throwsA(isA<MissingPluginException>()),
    );
  });

  test("a notification is a banner of the helper app", () async {
    final bus = _Bus()..install();
    final notices = WebOSNotifications(WebOSBus(), appId: "com.example.app");

    await notices.show("Sign in");
    await notices.withdraw();

    expect(bus.asked.map((a) => a.uri).toSet(), {
      "palm://com.palm.applicationManager/launch",
    });
    expect(bus.asked.map((a) => a.args), [
      {
        "id": "com.example.app.notify",
        "params": {"title": "Sign in"},
      },
      {
        "id": "com.example.app.notify",
        "params": {"clear": true},
      },
    ]);
  });

  test("a refused banner is reported", () async {
    _Bus()
      ..install()
      ..refuses = true;

    final shown = await WebOSNotifications(
      WebOSBus(),
      appId: "com.example.app",
    ).show("Sign in");

    expect(shown.isFailure, isTrue);
  });

  test("each new track that plays out of sight is announced once", () async {
    final binding = TestWidgetsFlutterBinding.instance
      ..handleAppLifecycleStateChanged(AppLifecycleState.paused);
    addTearDown(
      () => binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed),
    );
    final bus = _Bus()..install();
    final session = WebOSMediaSession(
      WebOSNotifications(WebOSBus(), appId: "com.example.app"),
    );
    Future<void> now(int track, String state, [String? artist]) =>
        session.setNowPlaying({
          "track": track,
          "state": state,
          "title": "Song $track",
          "artist": artist,
        });

    await now(1, "stopped");
    await now(1, "playing", "Band");
    await now(1, "paused", "Band");
    await now(1, "playing", "Band");
    await now(2, "playing");
    await pumpEventQueue();

    expect(bus.asked.map((a) => (a.args! as Map)["params"]), [
      {"title": "Song 1", "body": "Band"},
      {"title": "Song 2"},
    ]);
  });

  test("a track that starts in front of the user is not announced", () async {
    final bus = _Bus()..install();
    final session = WebOSMediaSession(
      WebOSNotifications(WebOSBus(), appId: "com.example.app"),
    );
    final binding = TestWidgetsFlutterBinding.instance
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    addTearDown(
      () => binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed),
    );
    const track = {"track": 1, "state": "playing", "title": "Song 1"};

    await session.setNowPlaying(track);
    // Leaving afterwards does not announce what was already seen.
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await session.setNowPlaying(track);
    await pumpEventQueue();

    expect(bus.asked, isEmpty);
  });
}
