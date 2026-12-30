import "dart:async";
import "dart:io";

import "package:amped_downloads/amped_downloads.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

class _FakeDownloader implements Downloader {
  final Map<String, Completer<void>> gates = {};
  final Set<String> failing = {};
  final List<String> started = [];

  @override
  Future<int> fetch(
    Uri url,
    File target, {
    required void Function(int received, int? total) onProgress,
    required bool Function() isCancelled,
  }) async {
    started.add(url.toString());
    final gate = gates[url.toString()];
    if (gate != null) await gate.future;
    if (isCancelled()) throw const DownloadCancelled();
    if (failing.contains(url.toString())) throw const HttpException("boom");
    target.writeAsBytesSync(List.filled(10, 1));
    onProgress(10, 10);
    return 10;
  }
}

DownloadRequest _request(String id, {bool auto = false, String group = "s"}) =>
    DownloadRequest(
      location: "amped-source://$group/$id",
      title: id,
      group: group,
      extension: "mp3",
      auto: auto,
    );

void main() {
  late Directory dir;
  late MemoryKeyValueStore store;
  late _FakeDownloader downloader;

  DownloadManager make({int concurrent = 2}) => DownloadManager(
    store: store,
    directory: () async => dir,
    urlOf: (location) async => "https://x/${location.split("/").last}",
    downloader: downloader,
    maxConcurrent: concurrent,
  );

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 20));

  setUp(() {
    dir = Directory.systemTemp.createTempSync("amped_downloads");
    store = MemoryKeyValueStore();
    downloader = _FakeDownloader();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test("downloads an item and reports its path and size", () async {
    final manager = make();
    await manager.restore();
    await manager.enqueue([_request("a")]);
    await settle();
    expect(manager.isDownloaded("amped-source://s/a"), isTrue);
    expect(
      File(manager.localPathOf("amped-source://s/a")!).existsSync(),
      isTrue,
    );
    expect(manager.totalBytes, 10);
  });

  test("runs at most maxConcurrent at once", () async {
    downloader.gates["https://x/a"] = Completer();
    downloader.gates["https://x/b"] = Completer();
    final manager = make(concurrent: 1);
    await manager.restore();
    await manager.enqueue([_request("a"), _request("b")]);
    await settle();
    expect(downloader.started, ["https://x/a"]);
    downloader.gates["https://x/a"]!.complete();
    await settle();
    expect(downloader.started, ["https://x/a", "https://x/b"]);
    downloader.gates["https://x/b"]!.complete();
    await settle();
    expect(manager.records.every((r) => r.isDone), isTrue);
  });

  test("a running download can be paused and resumed", () async {
    downloader.gates["https://x/a"] = Completer();
    final manager = make();
    await manager.restore();
    await manager.enqueue([_request("a")]);
    await settle();
    const location = "amped-source://s/a";
    await manager.pause(location);
    expect(manager.recordOf(location)!.status, DownloadStatus.paused);
    downloader.gates["https://x/a"]!.complete();
    await settle();
    expect(manager.recordOf(location)!.status, DownloadStatus.paused);
    expect(manager.isDownloaded(location), isFalse);

    downloader.gates.clear();
    await manager.resume(location);
    await settle();
    expect(manager.isDownloaded(location), isTrue);
  });

  test("a queued download can be paused before it starts", () async {
    downloader.gates["https://x/a"] = Completer();
    final manager = make(concurrent: 1);
    await manager.restore();
    await manager.enqueue([_request("a"), _request("b")]);
    await settle();
    await manager.pause("amped-source://s/b");
    downloader.gates["https://x/a"]!.complete();
    await settle();
    expect(downloader.started, ["https://x/a"]);
    expect(
      manager.recordOf("amped-source://s/b")!.status,
      DownloadStatus.paused,
    );
    await manager.resume("amped-source://s/b");
    await settle();
    expect(manager.isDownloaded("amped-source://s/b"), isTrue);
  });

  test("queued and paused downloads continue after a restart", () async {
    downloader.gates["https://x/a"] = Completer();
    final first = make(concurrent: 1);
    await first.restore();
    await first.enqueue([_request("a"), _request("b"), _request("c")]);
    await settle();
    await first.pause("amped-source://s/c");
    // The app quits with a running, a waiting and a paused download.
    downloader = _FakeDownloader();
    final second = make();
    await second.restore();
    await settle();
    expect(second.isDownloaded("amped-source://s/a"), isTrue);
    expect(second.isDownloaded("amped-source://s/b"), isTrue);
    expect(
      second.recordOf("amped-source://s/c")!.status,
      DownloadStatus.paused,
    );
  });

  test("a failure is kept in the app's words, over a restart too", () async {
    downloader.failing.add("https://x/a");
    final manager = DownloadManager(
      store: store,
      directory: () async => dir,
      urlOf: (location) async => "https://x/a",
      downloader: downloader,
      describeError: (error) => "Said: ${(error as HttpException).message}",
    );
    await manager.restore();
    await manager.enqueue([_request("a")]);
    await settle();
    expect(manager.recordOf("amped-source://s/a")!.error, "Said: boom");
    final next = make();
    await next.restore();
    expect(next.recordOf("amped-source://s/a")!.error, "Said: boom");
  });

  test("a failure is kept and can be retried", () async {
    downloader.failing.add("https://x/a");
    final manager = make();
    await manager.restore();
    await manager.enqueue([_request("a")]);
    await settle();
    expect(
      manager.recordOf("amped-source://s/a")!.status,
      DownloadStatus.failed,
    );
    downloader.failing.clear();
    await manager.retry("amped-source://s/a");
    await settle();
    expect(manager.isDownloaded("amped-source://s/a"), isTrue);
  });

  test(
    "the queue survives a restart; a running download is queued again",
    () async {
      downloader.gates["https://x/a"] = Completer();
      final first = make();
      await first.restore();
      await first.enqueue([_request("a"), _request("b")]);
      await settle();
      expect(first.isDownloaded("amped-source://s/b"), isTrue);

      downloader = _FakeDownloader();
      final second = make();
      await second.restore();
      await settle();
      expect(second.isDownloaded("amped-source://s/a"), isTrue);
      expect(second.isDownloaded("amped-source://s/b"), isTrue);
    },
  );

  test("a finished download whose file is gone is forgotten", () async {
    final first = make();
    await first.restore();
    await first.enqueue([_request("a")]);
    await settle();
    File(first.localPathOf("amped-source://s/a")!).deleteSync();
    final second = make();
    await second.restore();
    expect(second.recordOf("amped-source://s/a"), isNull);
  });

  test("remove deletes the file; removeAll empties the list", () async {
    final manager = make();
    await manager.restore();
    await manager.enqueue([_request("a"), _request("b")]);
    await settle();
    final path = manager.localPathOf("amped-source://s/a")!;
    await manager.remove(["amped-source://s/a"]);
    expect(File(path).existsSync(), isFalse);
    expect(manager.records, hasLength(1));
    await manager.removeAll();
    expect(manager.records, isEmpty);
    expect(manager.totalBytes, 0);
  });

  test("keepNewest deletes only older automatic downloads", () async {
    final manager = make();
    await manager.restore();
    await manager.enqueue([
      _request("1", auto: true),
      _request("2", auto: true),
      _request("3", auto: true),
      _request("old"),
    ]);
    await settle();
    await manager.keepNewest("s", 2, [
      "amped-source://s/3",
      "amped-source://s/2",
      "amped-source://s/1",
      "amped-source://s/old",
    ]);
    expect(manager.isDownloaded("amped-source://s/3"), isTrue);
    expect(manager.isDownloaded("amped-source://s/2"), isTrue);
    expect(manager.recordOf("amped-source://s/1"), isNull);
    // A manual download stays, however old.
    expect(manager.isDownloaded("amped-source://s/old"), isTrue);
  });

  test("an item already downloaded is not queued twice", () async {
    final manager = make();
    await manager.restore();
    await manager.enqueue([_request("a")]);
    await settle();
    await manager.enqueue([_request("a")]);
    await settle();
    expect(downloader.started, hasLength(1));
  });

  group("removing when free", () {
    const location = "amped-source://s/a";

    test("waits while the file is played, then deletes it", () async {
      final manager = make();
      addTearDown(manager.dispose);
      await manager.restore();
      await manager.enqueue([_request("a")]);
      await settle();
      final path = manager.localPathOf(location)!;

      var playing = true;
      manager.inUse = (which) => playing && which == location;
      await manager.remove([location]);
      await settle();
      // Forgotten at once, but the file stays for the player.
      expect(manager.recordOf(location), isNull);
      expect(File(path).existsSync(), isTrue);

      playing = false;
      await manager.deletePending();
      expect(File(path).existsSync(), isFalse);
    });

    test("a queue left by the last run is worked through at start", () async {
      final first = make();
      await first.restore();
      await first.enqueue([_request("a")]);
      await settle();
      final path = first.localPathOf(location)!;
      first.inUse = (_) => true;
      await first.remove([location]);
      await settle();
      expect(File(path).existsSync(), isTrue);
      first.dispose();

      final second = make();
      addTearDown(second.dispose);
      await second.restore();
      await settle();
      expect(File(path).existsSync(), isFalse);
    });
  });
}
