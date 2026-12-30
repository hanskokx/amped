import "dart:io";

import "package:amped/src/common/amped_dialog.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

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

  test("a copy that can't be read stays, and the dialog goes", () async {
    await start(unsaved: "");
    copy().writeAsBytesSync([0xC3, 0x28]);

    await h.shell.answerPlaylistRecovery(recover: true);

    expect(isAsking(), isFalse);
    expect(copy().existsSync(), isTrue);
  });
}
