import "package:amped/src/mobile/device_bridge.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel("amped/device");
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test("asks the phone for its AirPlay list", () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });

    expect(await DeviceBridge(channel).showRoutePicker(), isTrue);

    expect(calls.single.method, "showRoutePicker");
    expect(calls.single.arguments, isNull);
  });

  test("asks the phone to stay awake for a cast", () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });

    await DeviceBridge(channel).setCastAwake(true);

    expect(calls.single.method, "castAwake");
    expect(calls.single.arguments, {"awake": true});
  });

  test("asks the phone to stay awake for a video", () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });

    await DeviceBridge(channel).setVideoAwake(true);

    expect(calls.single.method, "videoAwake");
    expect(calls.single.arguments, {"awake": true});
  });

  test("picks media: videos where they are, sounds as copies", () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, "pickMedia");
      expect(call.arguments, {
        "videoExtensions": ["mp4"],
        "audioExtensions": ["ape"],
      });
      return {
        "videos": ["/videos/a.mp4"],
        "files": ["/tmp/one.mp3"],
        "skipped": 1,
        "failed": 2,
      };
    });
    final picked = await DeviceBridge(channel).pickMedia(["mp4"], ["ape"]);
    expect(picked.videos, ["/videos/a.mp4"]);
    expect(picked.files, ["/tmp/one.mp3"]);
    expect(picked.skipped, 1);
    expect(picked.failed, 2);

    messenger.setMockMethodCallHandler(channel, (call) async => null);
    final none = await DeviceBridge(channel).pickMedia(["mp4"], ["ape"]);
    expect([...none.videos, ...none.files], isEmpty);
  });

  test("picks, reads and forgets a video folder", () async {
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return switch (call.method) {
        "pickVideoFolder" => {"id": "/a", "name": "Films"},
        "videoFolderFiles" => ["/a/one.mp4"],
        _ => null,
      };
    });
    final bridge = DeviceBridge(channel);
    expect(await bridge.pickVideoFolder(), (id: "/a", name: "Films"));
    expect(await bridge.videoFolderFiles("/a", ["mp4"]), ["/a/one.mp4"]);
    await bridge.forgetVideoFolder("/a");
    expect(calls, [
      "pickVideoFolder",
      "videoFolderFiles",
      "forgetVideoFolder",
    ]);

    messenger.setMockMethodCallHandler(channel, (call) async => null);
    expect(await bridge.pickVideoFolder(), isNull);
    expect(await bridge.videoFolderFiles("/a", ["mp4"]), isNull);
  });

  test("hears where picked videos have moved to", () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, "movedVideos");
      return {"/old/a.mp4": "/new/a.mp4"};
    });
    expect(await DeviceBridge(channel).movedVideos(), {
      "/old/a.mp4": "/new/a.mp4",
    });

    messenger.setMockMethodCallHandler(channel, (call) async => null);
    expect(await DeviceBridge(channel).movedVideos(), isEmpty);
  });

  test("asks the phone to dim its screen", () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });

    await DeviceBridge(channel).setScreenDim(true);

    expect(calls.single.method, "screenDim");
    expect(calls.single.arguments, {"dim": true});
  });

  test("stages, commits and discards an Android tag write", () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == "prepareTagWrite") {
        return {"path": "/cache/tag-writes/edit.flac", "needsCommit": true};
      }
      return null;
    });
    final bridge = DeviceBridge(channel);

    final staged = await bridge.prepareTagWrite("/music/edit.flac");
    await bridge.commitTagWrite("/music/edit.flac", staged.path);
    await bridge.cancelTagWrite(staged.path);

    expect(staged.path, "/cache/tag-writes/edit.flac");
    expect(staged.needsCommit, isTrue);
    expect(calls.map((call) => call.method), [
      "prepareTagWrite",
      "commitTagWrite",
      "cancelTagWrite",
    ]);
    expect(calls[1].arguments, {
      "path": "/music/edit.flac",
      "stagedPath": staged.path,
    });
    expect(calls[2].arguments, {"stagedPath": staged.path});
  });

  test("hands a downloaded APK to Android's installer", () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });

    expect(await DeviceBridge(channel).installApk("/cache/a.apk"), isTrue);
    expect(calls.single.method, "installApk");
    expect(calls.single.arguments, {"path": "/cache/a.apk"});
  });

  group("whether the app is from a store", () {
    test("is what the phone says", () async {
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => call.method != "fromStore",
      );

      expect(await DeviceBridge(channel).fromStore(), isFalse);
    });

    test("is taken to be so when the phone does not say", () async {
      expect(await DeviceBridge(channel).fromStore(), isTrue);

      messenger.setMockMethodCallHandler(
        channel,
        (_) async => throw PlatformException(code: "no"),
      );
      expect(await DeviceBridge(channel).fromStore(), isTrue);
    });
  });

  group("the phone's own system", () {
    late List<MethodCall> calls;
    Object? Function(MethodCall call) reply = (_) => null;
    late DeviceBridge bridge;

    setUp(() {
      calls = [];
      reply = (_) => null;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return reply(call);
      });
      bridge = DeviceBridge(channel);
    });

    test("tells when the Music library or opened files change", () async {
      var music = 0;
      var files = 0;
      bridge.onMusicChanged = () {
        music++;
      };
      bridge.onFilesOpened = () {
        files++;
      };
      bridge.listen();
      for (final method in ["musicChanged", "filesOpened", "other"]) {
        await messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(MethodCall(method)),
          (_) {},
        );
      }
      expect((music, files), (1, 1));
    });

    test("hands over the files other apps asked it to open", () async {
      expect(await bridge.takeOpenedFiles(), isEmpty);
      reply = (_) => ["/a.mp3", "/b.mp3"];
      expect(await bridge.takeOpenedFiles(), ["/a.mp3", "/b.mp3"]);
    });

    test("shares a file and opens its settings", () async {
      await bridge.shareFile("/a.mp3");
      await bridge.openSettings();
      expect(calls.map((c) => c.method), ["shareFile", "openSettings"]);
      expect(calls.first.arguments, {"path": "/a.mp3"});
    });

    test("asks for access to the audio, the videos or both", () async {
      expect(await bridge.mediaAccess(), isFalse);
      expect(calls.last.method, "mediaAccess");
      expect(calls.last.arguments, {"audio": true, "video": false});
      expect(await bridge.mediaAccess(video: true), isFalse);
      expect(calls.last.arguments, {"audio": true, "video": true});
      expect(await bridge.mediaAccess(audio: false, video: true), isFalse);
      expect(calls.last.arguments, {"audio": false, "video": true});
      reply = (_) => true;
      expect(await bridge.mediaAccess(video: true), isTrue);
      expect(await bridge.musicAccess(), isTrue);
    });

    test("lists the Music library's songs, and exports one", () async {
      expect(await bridge.musicSongs(), isEmpty);
      reply = (call) => call.method == "musicSongs"
          ? [
              {"id": "1", "title": "One"},
            ]
          : "/folder/1.m4a";
      expect(await bridge.musicSongs(), [
        {"id": "1", "title": "One"},
      ]);
      expect(await bridge.musicExport("1", "/folder"), "/folder/1.m4a");
    });

    test("reads a song's artwork", () async {
      reply = (_) => Uint8List.fromList([1, 2]);
      expect(await bridge.musicArtwork("1"), Uint8List.fromList([1, 2]));
    });

    test("reads a frame of a video", () async {
      reply = (_) => Uint8List.fromList([3, 4]);
      expect(await bridge.videoFrame("/videos/a.mp4"), [3, 4]);
      expect(calls.single.method, "videoFrame");
      expect(calls.single.arguments, {"path": "/videos/a.mp4"});
    });

    test("a tag write answered wrongly is refused", () async {
      reply = (_) => {"path": 1};
      await expectLater(
        bridge.prepareTagWrite("/a.flac"),
        throwsFormatException,
      );
    });

    test("copies a folder picked in Files", () async {
      expect(await bridge.pickFolder("/dest", ["mp3"]), isNull);
      reply = (_) => {
        "paths": ["/dest/a.mp3"],
        "failed": 2,
      };
      final picked = await bridge.pickFolder("/dest", ["mp3", "m4a"]);
      expect(picked!.paths, ["/dest/a.mp3"]);
      expect(picked.failed, 2);
      expect(calls.last.arguments, {
        "destination": "/dest",
        "extensions": ["mp3", "m4a"],
      });
    });
  });
}
