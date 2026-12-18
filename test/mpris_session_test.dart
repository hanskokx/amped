import "dart:io";
import "dart:typed_data";

import "package:amped/src/app/mpris_session.dart";
import "package:dbus/dbus.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late DBusServer server;
  late MprisSession session;
  late DBusClient shell;
  late DBusRemoteObject player;
  final commands = <(String, double?)>[];

  DBusClient connect(DBusAddress address) =>
      DBusClient(address, authClient: DBusAuthClient(uid: "1000"));

  setUp(() async {
    commands.clear();
    server = DBusServer();
    final address = await server.listenAddress(
      DBusAddress.unix(dir: Directory.systemTemp),
    );
    session = MprisSession(
      (command, {position}) => commands.add((command, position)),
      client: connect(address),
    );
    shell = connect(address);
    player = DBusRemoteObject(
      shell,
      name: "org.mpris.MediaPlayer2.amped",
      path: DBusObjectPath("/org/mpris/MediaPlayer2"),
    );
    await session.setNowPlaying({
      "state": "playing",
      "title": "Llama Whippin' Intro",
      "artist": "DJ Mike Llama",
      "album": "Amped",
      "duration": 5,
      "elapsed": 1,
    });
  });

  tearDown(() async {
    await shell.close();
    await session.dispose();
    await server.close();
  });

  Future<DBusValue> property(String name) =>
      player.getProperty("org.mpris.MediaPlayer2.Player", name);

  // Where the session keeps the cover of track [track].
  File artFile(int track) =>
      File("${Directory.systemTemp.path}/amped-art-$pid-$track");

  test("publishes the current track", () async {
    expect(await property("PlaybackStatus"), const DBusString("Playing"));
    final metadata = (await property("Metadata")).asStringVariantDict();
    expect(metadata["xesam:title"], const DBusString("Llama Whippin' Intro"));
    expect(metadata["xesam:artist"], DBusArray.string(["DJ Mike Llama"]));
    expect(metadata["mpris:length"], const DBusInt64(5000000));
    final position = (await property("Position")).asInt64();
    expect(position, inInclusiveRange(1000000, 2000000));
  });

  test("publishes cover art as a file URL", () async {
    await session.setArtwork(Uint8List.fromList([1, 2, 3]));
    final metadata = (await property("Metadata")).asStringVariantDict();
    final url = Uri.parse(metadata["mpris:artUrl"]!.asString());
    expect(File.fromUri(url).readAsBytesSync(), [1, 2, 3]);
    await session.setArtwork(null);
    expect(File.fromUri(url).existsSync(), isFalse);
  });

  test("carries transport controls to the player", () async {
    const iface = "org.mpris.MediaPlayer2.Player";
    await player.callMethod(iface, "PlayPause", []);
    await player.callMethod(iface, "Next", []);
    await player.callMethod(iface, "Stop", []);
    final metadata = (await property("Metadata")).asStringVariantDict();
    await player.callMethod(iface, "SetPosition", [
      metadata["mpris:trackid"]!,
      const DBusInt64(3000000),
    ]);
    // Past the end skips to the next track, as the spec asks.
    await player.callMethod(iface, "Seek", [const DBusInt64(60000000)]);
    expect(commands, [
      ("togglePlayPause", null),
      ("next", null),
      ("stop", null),
      ("seek", 3.0),
      ("next", null),
    ]);
  });

  test("signals a seek", () async {
    final seeked = DBusRemoteObjectSignalStream(
      object: player,
      interface: "org.mpris.MediaPlayer2.Player",
      name: "Seeked",
    ).first;
    // Let the match rule reach the bus.
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await session.setNowPlaying({
      "state": "playing",
      "title": "Llama Whippin' Intro",
      "artist": "DJ Mike Llama",
      "album": "Amped",
      "duration": 5,
      "elapsed": 4,
    });
    final signal = await seeked.timeout(const Duration(seconds: 2));
    expect(signal.values.single.asInt64(), inInclusiveRange(4000000, 5000000));
  });

  const root = "org.mpris.MediaPlayer2";
  const iface = "org.mpris.MediaPlayer2.Player";

  test(
    "the root interface describes the player and does nothing else",
    () async {
      expect(
        await player.getProperty(root, "Identity"),
        const DBusString("amped"),
      );
      expect(
        await player.getProperty(root, "CanQuit"),
        const DBusBoolean(false),
      );
      final all = await player.getAllProperties(root);
      expect(all.keys, contains("SupportedUriSchemes"));
      await player.callMethod(root, "Raise", []);
      await player.callMethod(root, "Quit", []);
      await expectLater(
        player.callMethod(root, "Nonsense", []),
        throwsA(isA<DBusMethodResponseException>()),
      );
    },
  );

  test("the player's properties are all readable, and none writable", () async {
    final all = await player.getAllProperties(iface);
    expect(all["PlaybackStatus"], const DBusString("Playing"));
    expect(all["CanSeek"], const DBusBoolean(true));
    expect(all["CanControl"], const DBusBoolean(true));
    expect(all["Volume"], const DBusDouble(1));
    await expectLater(
      player.getProperty(iface, "Missing"),
      throwsA(isA<DBusMethodResponseException>()),
    );
    await expectLater(
      player.getProperty("org.example.Other", "Anything"),
      throwsA(isA<DBusMethodResponseException>()),
    );
    expect(await player.getAllProperties("org.example.Other"), isEmpty);
    await expectLater(
      player.setProperty(iface, "Volume", const DBusDouble(0.5)),
      throwsA(isA<DBusMethodResponseException>()),
    );
  });

  test("the remaining transport methods carry their commands", () async {
    await player.callMethod(iface, "Play", []);
    await player.callMethod(iface, "Pause", []);
    await player.callMethod(iface, "Previous", []);
    await player.callMethod(iface, "Seek", [const DBusInt64(2000000)]);
    expect(commands.map((c) => c.$1), [
      "play",
      "pause",
      "previous",
      "seek",
    ]);
    expect(commands.last.$2, inInclusiveRange(2.0, 4.0));
  });

  test(
    "a position for another track, or before the start, is ignored",
    () async {
      await player.callMethod(iface, "SetPosition", [
        DBusObjectPath("/org/amped/track/999"),
        const DBusInt64(1000000),
      ]);
      final id = (await property("Metadata"))
          .asStringVariantDict()["mpris:trackid"]!;
      await player.callMethod(iface, "SetPosition", [id, const DBusInt64(-5)]);
      expect(commands, isEmpty);
      // Seeking back past the start goes to zero.
      await player.callMethod(iface, "Seek", [const DBusInt64(-60000000)]);
      expect(commands.single, ("seek", 0.0));
    },
  );

  test("bad arguments and unknown methods are errors", () async {
    await expectLater(
      player.callMethod(iface, "OpenUri", [const DBusString("file:///x")]),
      throwsA(isA<DBusMethodResponseException>()),
    );
    await expectLater(
      player.callMethod(iface, "Seek", [const DBusString("later")]),
      throwsA(isA<DBusMethodResponseException>()),
    );
    await expectLater(
      player.callMethod(iface, "Dance", []),
      throwsA(isA<DBusMethodResponseException>()),
    );
    await expectLater(
      player.callMethod("org.example.Other", "Anything", []),
      throwsA(isA<DBusMethodResponseException>()),
    );
  });

  test("the object introspects its interfaces", () async {
    final xml = await player.introspect();
    expect(
      xml.interfaces.map((i) => i.name),
      containsAll([root, iface]),
    );
  });

  test(
    "with nothing playing it has no track and cannot play or seek",
    () async {
      await session.setNowPlaying({"state": "stopped"});
      expect(await property("PlaybackStatus"), const DBusString("Stopped"));
      expect(await property("CanPlay"), const DBusBoolean(false));
      expect(await property("CanSeek"), const DBusBoolean(false));
      final metadata = (await property("Metadata")).asStringVariantDict();
      expect(metadata["xesam:title"], isNull);
      expect(
        metadata["mpris:trackid"],
        DBusObjectPath("/org/mpris/MediaPlayer2/TrackList/NoTrack"),
      );
      // Nothing to seek in: the request is dropped.
      await player.callMethod(iface, "Seek", [const DBusInt64(1000000)]);
      expect(commands, isEmpty);
    },
  );

  test("a paused track keeps its position", () async {
    await session.setNowPlaying({
      "state": "paused",
      "title": "Llama Whippin' Intro",
      "artist": "DJ Mike Llama",
      "album": "Amped",
      "duration": 5,
      "elapsed": 2,
    });
    expect(await property("PlaybackStatus"), const DBusString("Paused"));
    final first = (await property("Position")).asInt64();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect((await property("Position")).asInt64(), first);
  });

  test("a second player takes a name of its own", () async {
    final address = await server.listenAddress(
      DBusAddress.unix(dir: Directory.systemTemp),
    );
    final second = MprisSession((_, {position}) {}, client: connect(address));
    await second.setNowPlaying({"state": "stopped"});
    final names = await shell.listNames();
    expect(
      names.where((n) => n.startsWith("org.mpris.MediaPlayer2.amped")),
      hasLength(2),
    );
    await second.dispose();
  });

  test("without a bus it stays quiet", () async {
    final lonely = MprisSession(
      (_, {position}) {},
      client: DBusClient(
        DBusAddress.unix(path: "${Directory.systemTemp.path}/no-such-bus"),
      ),
    );
    await lonely.setNowPlaying({"state": "playing", "title": "A"});
    await lonely.setArtwork(Uint8List.fromList([1]));
    await lonely.dispose();
  });

  test("says nothing once disposed", () async {
    await session.dispose();
    await session.setArtwork(Uint8List.fromList([1, 2, 3]));
    await session.setNowPlaying({"state": "playing", "title": "Ghost"});
    expect(artFile(1).existsSync(), isFalse);
  });

  test("cleans up when disposed while a picture is on its way", () async {
    // The write is in flight when the session goes away, the way closing
    // the app raced a cover read on its way to the media session.
    final art = session.setArtwork(Uint8List.fromList([1, 2, 3]));
    await session.dispose();
    await art;
    expect(artFile(1).existsSync(), isFalse);
  });
}
