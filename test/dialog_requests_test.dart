import "dart:typed_data";

import "package:amped/src/app/backup_actions.dart";
import "package:amped/src/app/dialog_manager.dart";
import "package:amped/src/app/dialog_requests.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/painting.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "shell_fakes.dart";

class _Controller implements AppWindowController {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Dialogs implements DialogManager {
  final List<String> calls = [];
  @override
  final Map<AmpedDialog, AppWindowController> windows = {};

  @override
  void open(AmpedDialog dialog) {
    calls.add("open ${dialog.name}");
    windows[dialog] = _Controller();
  }

  @override
  void close(AmpedDialog dialog) {
    calls.add("close ${dialog.name}");
    windows.remove(dialog);
  }

  @override
  void keepShape(AmpedDialog dialog, double aspect) =>
      calls.add("shape ${dialog.name} $aspect");

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Dialogs dialogs;
  late PlayerState player;
  late DialogRequests requests;

  setUp(() async {
    dialogs = _Dialogs();
    player = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: QuietEngine(),
    );
    requests = DialogRequests(player: player, dialogs: dialogs);
    await player.playlist.add(["/a.mp3", "/b.mp3", "http://radio.example/s"]);
  });

  group("Restoring a backup", () {
    test("asks, and closing the question means no", () async {
      final first = requests.promptRestoreBackup("from today");
      expect(requests.restoreBackupRequest?.details, "from today");
      final second = requests.promptRestoreBackup("again");
      expect(await first, isFalse);

      requests.answerRestoreBackup(restore: true);

      expect(await second, isTrue);
    });

    test("shows a notice until it is closed", () async {
      await requests.showRestoreNotice((
        title: "t",
        kind: NoticeKind.done,
        lines: ["l"],
        offersQuit: true,
      ));
      expect(requests.restoreNotice?.lines, ["l"]);
      expect(dialogs.windows.keys, contains(AmpedDialog.restoreResult));

      requests.closeRestoreNotice();

      expect(dialogs.windows.keys, isNot(contains(AmpedDialog.restoreResult)));
    });
  });

  group("File Info", () {
    test("goes through the files one by one, and lists the URLs", () {
      requests.showFileInfo(["/a.mp3", "/b.mp3", "http://radio.example/s"]);
      expect(requests.fileInfoPath, "/a.mp3");
      expect(requests.itemInfoLocations, ["http://radio.example/s"]);
      expect(dialogs.calls, ["open fileInfo", "open itemInfo"]);

      requests.closeFileInfo(ok: true);
      expect(requests.fileInfoPath, "/b.mp3");
      requests.closeFileInfo(ok: true);
      expect(requests.fileInfoPath, isNull);
      expect(dialogs.windows.containsKey(AmpedDialog.fileInfo), isFalse);
    });

    test("Cancel drops the rest", () {
      requests.showFileInfo(["/a.mp3", "/b.mp3"]);
      requests.closeFileInfo(ok: false);
      expect(requests.fileInfoPath, isNull);
    });

    test("closing the window is a Cancel", () {
      requests.showFileInfo(["/a.mp3", "/b.mp3"]);
      requests.fileInfoDismissed();
      requests.closeFileInfo(ok: true);
      expect(requests.fileInfoPath, isNull);
    });

    test("the selection's entries, or the current one", () {
      player.playlist.select({1, 0});
      requests.showSelectedFileInfo();
      expect(requests.fileInfoPath, "/a.mp3");
      requests.showCurrentFileInfo();
      expect(requests.fileInfoPath, player.playlist.currentEntry!.location);
    });

    test("nothing current, nothing shown", () {
      player.playlist.clear();
      requests.showCurrentFileInfo();
      expect(dialogs.calls, isEmpty);
    });

    test("showing items again replaces the open dialog", () {
      requests.showItemInfo(["http://a/"]);
      requests.showItemInfo(["http://b/"]);
      expect(dialogs.calls, [
        "open itemInfo",
        "close itemInfo",
        "open itemInfo",
      ]);
    });
  });

  group("the network sign-in", () {
    test("is answered with the login", () async {
      final answer = requests.promptRemoteLogin(
        const RemoteLoginRequest("smb://nas"),
      );
      expect(requests.remoteLoginRequest!.server, "smb://nas");
      requests.answerRemoteLogin(const RemoteLogin("me", "pw"));
      expect(await answer, const RemoteLogin("me", "pw"));
      expect(dialogs.windows.containsKey(AmpedDialog.remoteLogin), isFalse);
    });

    test("a new request waits for the one before", () async {
      final first = requests.promptRemoteLogin(
        const RemoteLoginRequest("smb://one"),
      );
      final second = requests.promptRemoteLogin(
        const RemoteLoginRequest("smb://two"),
      );
      expect(requests.remoteLoginRequest!.server, "smb://one");
      requests.answerRemoteLogin(const RemoteLogin("me", "pw"));
      expect(await first, const RemoteLogin("me", "pw"));
      await pumpEventQueue();
      expect(requests.remoteLoginRequest!.server, "smb://two");
      expect(dialogs.windows.containsKey(AmpedDialog.remoteLogin), isTrue);
      requests.answerRemoteLogin(null);
      expect(await second, isNull);
      // Answering twice is harmless.
      requests.answerRemoteLogin(null);
    });
  });

  group("resume", () {
    test("answers whether to continue", () async {
      final answer = requests.promptResume(
        "Episode",
        const Duration(minutes: 3),
      );
      expect(requests.resumeRequest!.title, "Episode");
      requests.answerResume(resume: true);
      expect(await answer, isTrue);
    });

    test("a newer question answers the older one with a restart", () async {
      final first = requests.promptResume("A", Duration.zero);
      final second = requests.promptResume("B", Duration.zero);
      expect(await first, isFalse);
      requests.answerResume(resume: false);
      expect(await second, isFalse);
    });
  });

  group("clear library", () {
    test("answers whether to clear", () async {
      final answer = requests.promptClearLibrary(watchFolders: true);
      expect(requests.clearLibraryRequest!.watchFolders, isTrue);
      requests.answerClearLibrary(clear: true);
      expect(await answer, isTrue);
      expect(dialogs.windows.containsKey(AmpedDialog.clearLibrary), isFalse);
    });

    test("a newer question answers the older one with a keep", () async {
      final first = requests.promptClearLibrary(watchFolders: false);
      final second = requests.promptClearLibrary(watchFolders: false);
      expect(await first, isFalse);
      requests.answerClearLibrary(clear: false);
      expect(await second, isFalse);
    });
  });

  group("remove source", () {
    test("answers whether to remove", () async {
      final answer = requests.promptRemoveSource(question: "Remove Home?");
      expect(requests.removeSourceRequest!.question, "Remove Home?");
      requests.answerRemoveSource(remove: true);
      expect(await answer, isTrue);
      expect(dialogs.windows.containsKey(AmpedDialog.removeSource), isFalse);
    });

    test("a newer question answers the older one with a keep", () async {
      final first = requests.promptRemoveSource(question: "a");
      final second = requests.promptRemoveSource(question: "b");
      expect(await first, isFalse);
      requests.answerRemoveSource(remove: false);
      expect(await second, isFalse);
    });
  });

  group("artwork", () {
    test("takes the picture's shape once it is known", () async {
      final image = MemoryImage(_png);
      requests.showArtwork("Cover", image);
      expect(requests.artwork!.title, "Cover");
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(dialogs.calls.first, "open artwork");
    });

    test("showing another picture drops the first one's listener", () {
      requests.showArtwork("One", MemoryImage(_png));
      requests.showArtwork("Two", MemoryImage(_png));
      expect(requests.artwork!.title, "Two");
    });
  });

  group("update and metadata", () {
    test("the update dialog is opened again for a newer release", () {
      requests.showUpdate();
      requests.showUpdate();
      expect(dialogs.calls, ["open update", "close update", "open update"]);
      requests.closeUpdate();
      requests.closeUpdate();
    });

    test("the selected files, without URLs, are edited together", () {
      player.playlist.select({2, 0});
      requests.showEditMetadata();
      expect(requests.editMetadataPaths, ["/a.mp3"]);
      requests.showEditMetadataFor(["/b.mp3"]);
      expect(requests.editMetadataPaths, ["/b.mp3"]);
      expect(dialogs.calls.contains("close editMetadata"), isTrue);
    });

    test("no paths, no dialog", () {
      requests.showEditMetadataFor(const []);
      expect(dialogs.calls, isEmpty);
    });
  });
}

/// A one pixel PNG.
final Uint8List _png = Uint8List.fromList([
  0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00, 0x00, 0x00, 0x0d, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1f, 0x15, 0xc4, 0x89, 0x00, 0x00, 0x00,
  0x0d, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9c, 0x63, 0xf8, 0xff, 0xff, 0x3f,
  0x00, 0x05, 0xfe, 0x02, 0xfe, 0xdc, 0xcc, 0x59, 0xe7, 0x00, 0x00, 0x00,
  0x00, 0x49, 0x45, 0x4e, 0x44, 0xae, 0x42, 0x60, 0x82,
]);
