import "dart:io";

import "package:amped_downloads/amped_downloads.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

String _feed(List<(String, String)> episodes) =>
    """
<?xml version="1.0"?>
<rss version="2.0" xmlns:itunes="http://www.itunes.com/dtds/podcast-1.0.dtd">
<channel>
  <title>Show</title>
  ${[for (final (name, date) in episodes) '<item><title>$name</title><pubDate>$date</pubDate><enclosure url="http://audio/$name.mp3" type="audio/mpeg" length="2000"/></item>'].join("\n")}
</channel>
</rss>""";

class _Store implements RemoteCredentialStore {
  final Map<String, RemoteLogin> logins = {};
  @override
  Future<RemoteLogin?> read(String server) async => logins[server];
  @override
  Future<void> write(String server, RemoteLogin login) async =>
      logins[server] = login;
  @override
  Future<void> delete(String server) async => logins.remove(server);
}

class _Fetcher implements Downloader {
  @override
  Future<int> fetch(
    Uri url,
    File target, {
    required void Function(int received, int? total) onProgress,
    required bool Function() isCancelled,
  }) async {
    target.writeAsBytesSync([1, 2, 3]);
    return 3;
  }
}

const _jan = "Tue, 03 Jan 2023 10:00:00 +0000";
const _feb = "Fri, 03 Feb 2023 10:00:00 +0000";
const _mar = "Fri, 03 Mar 2023 10:00:00 +0000";

void main() {
  late HttpServer http;
  late String body;
  late Directory dir;
  late DownloadManager downloads;
  late LibrarySourceManager manager;

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 50));

  setUp(() async {
    body = _feed([("One", _jan)]);
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) {
      request.response
        ..write(body)
        ..close();
    });
    dir = Directory.systemTemp.createTempSync("amped_offline");
    manager = LibrarySourceManager(
      store: MemoryKeyValueStore(),
      local: MediaLibrary(readTags: (files) async => const []),
      credentials: _Store(),
    );
    downloads = DownloadManager(
      store: MemoryKeyValueStore(),
      directory: () async => dir,
      urlOf: (location) async => "http://audio/file",
      downloader: _Fetcher(),
    );
    await downloads.restore();
    manager.downloads = downloads;
    addTearDown(() {
      manager.dispose();
      downloads.dispose();
      http.close(force: true);
      dir.deleteSync(recursive: true);
    });
  });

  Future<RemoteSourceConfig> subscribe({SourceSettings? settings}) async {
    final config = await manager.addPodcast(
      name: "",
      feed: "http://127.0.0.1:${http.port}/feed.xml",
      settings: settings,
    );
    await manager.open(config.id);
    return config;
  }

  test("an offline copy is played instead of the stream", () async {
    final config = await subscribe();
    final location = SourceLocation.build(config.id, "http://audio/One.mp3");
    expect(await manager.resolve(location), "http://audio/One.mp3");
    expect(manager.isDownloaded(location), isFalse);

    await manager.download([location]);
    await settle();
    expect(manager.isDownloaded(location), isTrue);
    final path = await manager.resolve(location);
    expect(path, startsWith(dir.path));
    expect(File(path).existsSync(), isTrue);

    await manager.removeDownloads([location]);
    expect(manager.isDownloaded(location), isFalse);
    expect(await manager.resolve(location), "http://audio/One.mp3");
  });

  test(
    "new episodes download by themselves, and only the newest are kept",
    () async {
      final config = await subscribe(
        settings: SourceSettings.usualFor(
          podcast: true,
        ).copyWith(autoDownload: true, keepEpisodes: 1),
      );
      // The episodes that were there already are not downloaded.
      await manager.refreshPodcasts();
      await settle();
      expect(downloads.records, isEmpty);

      body = _feed([("Two", _feb), ("One", _jan)]);
      await manager.refreshPodcasts();
      await settle();
      final two = SourceLocation.build(config.id, "http://audio/Two.mp3");
      expect(downloads.isDownloaded(two), isTrue);

      body = _feed([("Three", _mar), ("Two", _feb), ("One", _jan)]);
      await manager.refreshPodcasts();
      await settle();
      expect(
        downloads.isDownloaded(
          SourceLocation.build(config.id, "http://audio/Three.mp3"),
        ),
        isTrue,
      );
      // Only one is kept: the older automatic download was deleted.
      expect(downloads.recordOf(two), isNull);
    },
  );

  test("a podcast without automatic downloading downloads nothing", () async {
    await subscribe();
    body = _feed([("Two", _feb), ("One", _jan)]);
    await manager.refreshPodcasts();
    await settle();
    expect(downloads.records, isEmpty);
  });

  test("removing a source deletes its downloads", () async {
    final config = await subscribe();
    await manager.download([
      SourceLocation.build(config.id, "http://audio/One.mp3"),
    ]);
    await settle();
    expect(downloads.records, hasLength(1));
    await manager.remove(config.id);
    expect(downloads.records, isEmpty);
  });

  test(
    "the size of a download comes from the feed, until it is saved",
    () async {
      final config = await subscribe();
      final location = SourceLocation.build(config.id, "http://audio/One.mp3");
      expect(manager.tagsOf(location)?.size, 2000);
      final two = SourceLocation.build(config.id, "http://audio/Two.mp3");
      expect(manager.downloadSizeOf([location, two]), (
        bytes: 2000,
        unknown: 1,
      ));
      await manager.download([location]);
      await settle();
      expect(manager.downloadSizeOf([location]), (bytes: 0, unknown: 0));
      expect(downloads.recordOf(location)?.podcast, isTrue);
    },
  );

  test("a source's downloads are counted and can be deleted alone", () async {
    final config = await subscribe();
    expect(manager.downloadsOf(config.id), (count: 0, bytes: 0));
    await manager.download([
      SourceLocation.build(config.id, "http://audio/One.mp3"),
    ]);
    await settle();
    final used = manager.downloadsOf(config.id);
    expect(used.count, 1);
    expect(used.bytes, greaterThan(0));
    await manager.removeSourceDownloads(config.id);
    expect(downloads.records, isEmpty);
    expect(manager.remotes.map((r) => r.id), contains(config.id));
  });

  test("the download settings survive being saved", () {
    final settings = SourceSettings.usualFor(
      podcast: true,
    ).copyWith(autoDownload: true, keepEpisodes: 10);
    final config = RemoteSourceConfig(
      id: "a",
      type: RemoteSourceType.podcast,
      name: "n",
      server: "s",
      user: "u",
      settings: settings,
    );
    final loaded = RemoteSourceConfig.fromJson(config.toJson()).settings;
    expect(loaded.autoDownload, isTrue);
    expect(loaded.keepEpisodes, 10);
    // A podcast saved before there were downloads doesn't download.
    final old = config.toJson();
    (old["settings"] as Map<String, dynamic>)
      ..remove("autoDownload")
      ..remove("keepEpisodes");
    final plain = RemoteSourceConfig.fromJson(old).settings;
    expect(plain.autoDownload, isFalse);
    expect(plain.keepEpisodes, SourceSettings.defaultKeepEpisodes);
  });

  test("a listened episode is deleted only when asked for", () async {
    Future<void> listen(RemoteSourceConfig config) async {
      final location = SourceLocation.build(config.id, "http://audio/One.mp3");
      await manager.download([location]);
      await settle();
      expect(manager.isDownloaded(location), isTrue);
      // Halfway: not listened yet.
      await manager.saveProgress(
        location,
        const Duration(minutes: 5),
        const Duration(minutes: 10),
      );
      expect(manager.isDownloaded(location), isTrue);
      await manager.saveProgress(
        location,
        const Duration(minutes: 9, seconds: 30),
        const Duration(minutes: 10),
      );
    }

    final kept = await subscribe();
    await listen(kept);
    expect(
      manager.isDownloaded(
        SourceLocation.build(kept.id, "http://audio/One.mp3"),
      ),
      isTrue,
    );
    await manager.remove(kept.id);

    final deleting = await subscribe(
      settings: SourceSettings.usualFor(
        podcast: true,
      ).copyWith(deleteListened: true),
    );
    await listen(deleting);
    expect(
      manager.isDownloaded(
        SourceLocation.build(deleting.id, "http://audio/One.mp3"),
      ),
      isFalse,
    );
    expect(SourceSettings.usualFor(podcast: true).deleteListened, isFalse);
    expect(
      SourceSettings.fromJson(
        SourceSettings.usualFor(
          podcast: true,
        ).copyWith(deleteListened: true).toJson(),
        SourceSettings.usualFor(podcast: true),
      ).deleteListened,
      isTrue,
    );
  });
}
