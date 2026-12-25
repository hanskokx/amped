import "dart:io";

import "package:amped_downloads/amped_downloads.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

class _Instant implements Downloader {
  @override
  Future<int> fetch(
    Uri url,
    File target, {
    required void Function(int received, int? total) onProgress,
    required bool Function() isCancelled,
  }) async {
    await target.writeAsBytes(List.filled(10, 0));
    return 10;
  }
}

void main() {
  late Directory folder;
  late MemoryKeyValueStore store;
  var metered = false;

  setUp(() {
    folder = Directory.systemTemp.createTempSync("rules");
    store = MemoryKeyValueStore();
    metered = false;
  });

  tearDown(() => folder.deleteSync(recursive: true));

  DownloadManager make(DownloadSettings settings) => DownloadManager(
    store: store,
    directory: () async => folder,
    urlOf: (location) async => "https://example.com/$location",
    downloader: _Instant(),
    settings: settings,
    isMetered: () async => metered,
  );

  DownloadRequest request(String location, {bool auto = false}) =>
      DownloadRequest(
        location: location,
        title: location,
        group: "g",
        auto: auto,
      );

  Future<void> settle() => Future<void>.delayed(
    const Duration(milliseconds: 50),
  );

  test("Wi-Fi only holds downloads on a metered connection", () async {
    final settings = DownloadSettings(store)..change(wifiOnly: true);
    final downloads = make(settings);
    addTearDown(downloads.dispose);
    metered = true;
    await downloads.enqueue([request("a")]);
    await settle();
    expect(downloads.recordOf("a")!.status, DownloadStatus.queued);

    // Turning the setting off lets it run.
    settings.change(wifiOnly: false);
    await settle();
    expect(downloads.isDownloaded("a"), isTrue);
  });

  test("the limit holds automatic downloads, not ones asked for", () async {
    final settings = DownloadSettings(store)..change(limitBytes: 10);
    final downloads = make(settings);
    addTearDown(downloads.dispose);
    await downloads.enqueue([request("a")]);
    await settle();
    await downloads.enqueue([request("b", auto: true), request("c")]);
    await settle();
    expect(downloads.recordOf("b")!.status, DownloadStatus.queued);
    expect(downloads.isDownloaded("c"), isTrue);

    // Room made, the waiting one goes.
    await downloads.remove(["a", "c"]);
    await settle();
    expect(downloads.isDownloaded("b"), isTrue);
  });

  test("the settings are saved", () {
    DownloadSettings(store).change(
      wifiOnly: true,
      autoDownload: true,
      keepEpisodes: 3,
      deletePlayed: true,
      limitBytes: 1 << 30,
    );
    final loaded = DownloadSettings(store);
    expect(loaded.wifiOnly, isTrue);
    expect(loaded.autoDownload, isTrue);
    expect(loaded.keepEpisodes, 3);
    expect(loaded.deletePlayed, isTrue);
    expect(loaded.limitBytes, 1 << 30);
  });
}
