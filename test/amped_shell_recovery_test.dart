import "dart:async";
import "dart:io";

import "package:amped/src/common/amped_dialog.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "shell_fakes.dart";
import "shell_harness.dart";

void main() {
  const String lost = "https://example.com/lost.mp3";

  late ShellHarness h;

  Future<void> start({String? unsaved}) async {
    h = await ShellHarness.start(unsavedPlaylist: unsaved);
    addTearDown(h.stop);
    await h.shell.offerPlaylistRecovery();
  }

  File copy() => File("${h.dir.path}/amped/Amped.recovery.m3u8");

  bool isAsking() =>
      h.shell.dialogManager.windows.containsKey(AmpedDialog.recoverPlaylist);

  /// Whether a change made now is copied. Waits out the real delay of 5 s.
  Future<bool> copiesChanges() async {
    const String added = "https://example.com/added.mp3";
    await h.player.playlist.add([added]);
    await Future<void>.delayed(const Duration(seconds: 6));
    return copy().existsSync() && copy().readAsStringSync().contains(added);
  }

  setUpAll(enableFlutterWindowing);

  test("without a copy nothing is asked, and changes are copied", () async {
    await start();

    expect(isAsking(), isFalse);
    expect(await copiesChanges(), isTrue);
  });

  test("a copy is asked about and not loaded", () async {
    await start(unsaved: "#EXTM3U\n$lost\n");

    expect(isAsking(), isTrue);
    expect(h.player.playlist.isEmpty, isTrue);
  });

  test("Recover loads it, and changes are copied from then on", () async {
    await start(unsaved: "#EXTM3U\n$lost\n");

    await h.shell.answerPlaylistRecovery(recover: true);

    expect(isAsking(), isFalse);
    expect(h.player.playlist.entries.single.location, lost);
    expect(await copiesChanges(), isTrue);
  });

  test("Discard deletes it, and changes are copied from then on", () async {
    await start(unsaved: "#EXTM3U\n$lost\n");

    await h.shell.answerPlaylistRecovery(recover: false);

    expect(isAsking(), isFalse);
    expect(copy().existsSync(), isFalse);
    expect(h.player.playlist.isEmpty, isTrue);
    expect(await copiesChanges(), isTrue);
  });

  test("closing the window leaves it through a save", () async {
    await start(unsaved: "#EXTM3U\n$lost\n");
    final manager = h.shell.dialogManager;

    manager.destroyed(
      AmpedDialog.recoverPlaylist,
      manager.windows[AmpedDialog.recoverPlaylist],
    );
    expect(await copiesChanges(), isFalse);
    final saved = await h.shell.persistence.savePlaylist();

    expect(saved.isSuccess, isTrue);
    expect(copy().readAsStringSync(), contains(lost));
  });

  test("files that fail to open at the start don't stop it", () async {
    h = await ShellHarness.start(
      launch: (paths: ["/music/a.mp3"], add: false),
      engine: _BrokenEngine(),
    );
    addTearDown(h.stop);
    await h.shell.offerPlaylistRecovery();

    expect(await copiesChanges(), isTrue);
  });

  test("it does not wait for an opened file to play", () async {
    final _StuckEngine engine = _StuckEngine();
    h = await ShellHarness.start(
      unsavedPlaylist: "#EXTM3U\n$lost\n",
      launch: (paths: ["/music/a.mp3"], add: false),
      engine: engine,
    );
    addTearDown(h.stop);
    await h.shell.offerPlaylistRecovery().timeout(const Duration(seconds: 2));

    expect(engine.wasAsked, isTrue);
    expect(isAsking(), isTrue);
    expect(h.player.playlist.length, 1);
  });

  test("a bug in saving the windows at quit leaves the playlist saved, and "
      "the copy goes", () async {
    final _BrokenWindows settings = _BrokenWindows();
    h = await ShellHarness.start(settings: settings);
    addTearDown(h.stop);
    await h.player.playlist.add([lost]);
    h.shell.dialogManager.open(AmpedDialog.searchPlaylist);
    settings.isBroken = true;

    await expectLater(h.shell.saveForQuit(), throwsStateError);
    settings.isBroken = false;

    expect(
      File("${h.dir.path}/amped/Amped.m3u8").readAsStringSync(),
      contains(lost),
    );
  });

  test(
    "a copy that can't be read goes aside, and so does the dialog",
    () async {
      await start(unsaved: "");
      copy().writeAsBytesSync([0xC3, 0x28]);

      await h.shell.answerPlaylistRecovery(recover: true);

      expect(isAsking(), isFalse);
      expect(copy().existsSync(), isFalse);
    },
  );
}

/// Settings that no window's place can be saved in.
class _BrokenWindows extends MemoryKeyValueStore {
  bool isBroken = false;

  @override
  Future<void> setStringList(String key, List<String> value) async {
    if (isBroken) throw StateError("broken");
    await super.setStringList(key, value);
  }
}

/// An engine that never gets a track going.
class _StuckEngine extends QuietEngine {
  bool wasAsked = false;

  @override
  Future<Duration?> play(
    String location, {
    required double volume,
    required double speed,
    required void Function() onFinished,
    Duration? crossfade,
  }) {
    wasAsked = true;
    return Completer<Duration?>().future;
  }
}

/// An engine that runs into a bug the first time it is stopped, which opening
/// a file does before the playlist holds it.
class _BrokenEngine extends QuietEngine {
  bool _hasFailed = false;

  @override
  Future<void> stop() {
    if (_hasFailed) return super.stop();
    _hasFailed = true;
    throw StateError("broken");
  }
}
