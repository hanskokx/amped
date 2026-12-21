import "dart:convert";
import "dart:io";

import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_podcast/amped_podcast.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

KeyValueStore settings = MemoryKeyValueStore();

const _feed = """
<?xml version="1.0"?>
<rss version="2.0" xmlns:itunes="http://www.itunes.com/dtds/podcast-1.0.dtd">
<channel>
  <title>Show</title>
  <itunes:author>Host</itunes:author>
  <description>About the show.</description>
  <itunes:image href="http://img/show.jpg"/>
  <item>
    <title>Two</title>
    <description><![CDATA[<p>Hello &amp; <b>world</b></p><p>Second.</p>]]></description>
    <pubDate>Tue, 03 Jan 2023 10:00:00 +0000</pubDate>
    <itunes:duration>1:02:03</itunes:duration>
    <itunes:image href="http://img/two.jpg"/>
    <enclosure url="http://audio/two.mp3" type="audio/mpeg"/>
  </item>
  <item>
    <title>One</title>
    <itunes:duration>90</itunes:duration>
    <enclosure url="http://audio/one.mp3" type="audio/mpeg"/>
  </item>
  <item><title>No audio</title></item>
</channel>
</rss>""";

class _MemoryStore implements RemoteCredentialStore {
  final Map<String, RemoteLogin> logins = {};

  @override
  Future<RemoteLogin?> read(String server) async => logins[server];

  @override
  Future<void> write(String server, RemoteLogin login) async =>
      logins[server] = login;

  @override
  Future<void> delete(String server) async => logins.remove(server);
}

void main() {
  late HttpServer http;
  String address() => "http://127.0.0.1:${http.port}";

  /// What the fake serves as the feed.
  late String feedBody;

  /// The bodies of the progress updates the Audiobookshelf fake received.
  late List<Map<String, dynamic>> patches;

  /// The bodies of the podcast subscriptions the Audiobookshelf fake got.
  late List<Map<String, dynamic>> subscriptions;

  setUp(() async {
    settings = MemoryKeyValueStore();
    patches = [];
    subscriptions = [];
    feedBody = _feed;
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) {
      final response = request.response;
      final path = request.uri.path;
      final authorized =
          request.headers.value("Authorization") == "Bearer abs-token";
      if (path == "/feed.xml") {
        response
          ..write(feedBody)
          ..close();
      } else if (path.startsWith("/api/") && !authorized) {
        response
          ..statusCode = HttpStatus.unauthorized
          ..close();
      } else if (path == "/api/libraries") {
        response
          ..write(
            jsonEncode({
              "libraries": [
                {"id": "b", "mediaType": "book"},
                {
                  "id": "p",
                  "mediaType": "podcast",
                  "folders": [
                    {"id": "pf", "fullPath": "/podcasts"},
                  ],
                },
              ],
            }),
          )
          ..close();
      } else if (request.method == "POST" && path == "/api/podcasts") {
        utf8.decoder.bind(request).join().then((body) {
          subscriptions.add(jsonDecode(body) as Map<String, dynamic>);
          response.close();
        });
      } else if (path == "/api/libraries/p/items") {
        response
          ..write(
            jsonEncode({
              "results": [
                {"id": "item1"},
              ],
            }),
          )
          ..close();
      } else if (request.method == "PATCH" &&
          path == "/api/me/progress/item1/ep1") {
        utf8.decoder.bind(request).join().then((body) {
          patches.add(jsonDecode(body) as Map<String, dynamic>);
          response.close();
        });
      } else if (path == "/api/me") {
        response
          ..write(
            jsonEncode({
              "mediaProgress": [
                {
                  "libraryItemId": "item1",
                  "episodeId": "ep1",
                  "progress": 0.25,
                  "isFinished": false,
                },
              ],
            }),
          )
          ..close();
      } else if (path == "/api/me/progress/item1/ep1") {
        response
          ..write(
            jsonEncode({
              "currentTime": 754.5,
              "progress": 0.25,
              "isFinished": false,
            }),
          )
          ..close();
      } else if (path == "/api/items/item1") {
        response
          ..write(
            jsonEncode({
              "id": "item1",
              "media": {
                "metadata": {
                  "title": "ABS Show",
                  "author": "Narrator",
                  "description": "<p>The <i>show</i>.</p>",
                },
                "episodes": [
                  {
                    "id": "ep1",
                    "title": "Ep",
                    "description": "About &quot;Ep&quot;<br>Line two",
                    "episode": "4",
                    "publishedAt": 1672574400000,
                    "audioFile": {"ino": "99", "duration": 12.5},
                  },
                ],
              },
            }),
          )
          ..close();
      } else {
        response
          ..statusCode = HttpStatus.notFound
          ..close();
      }
    });
  });

  tearDown(() => http.close(force: true));

  test("a feed with no saved login still loads: it has no sign-in", () async {
    final store = _MemoryStore();
    final manager = LibrarySourceManager(
      store: settings,
      local: MediaLibrary(readTags: (files) async => const []),
      credentials: store,
    );
    addTearDown(manager.dispose);
    final config = await manager.addPodcast(
      name: "",
      feed: "${address()}/feed.xml",
    );
    store.logins.clear();
    await manager.open(config.id);
    expect(manager.errorOf(config.id), isNull);
    expect(manager.needsLogin(config.id), isFalse);
    final section = manager.sections(localLabel: "Local").last;
    expect(section.sources.single.library!.tracks, hasLength(2));
  });

  test("a whole podcast is told from some of its episodes", () async {
    final manager = LibrarySourceManager(
      store: settings,
      local: MediaLibrary(readTags: (files) async => const []),
      credentials: _MemoryStore(),
    );
    addTearDown(manager.dispose);
    final config = await manager.addPodcast(
      name: "",
      feed: "${address()}/feed.xml",
    );
    await manager.open(config.id);
    final tracks = manager
        .sections(localLabel: "Local")
        .last
        .sources
        .single
        .library!
        .tracks;
    final paths = [for (final track in tracks) track.path];
    final whole = manager.collectionOf(paths);
    expect(whole?.kind, SourceCollectionKind.podcast);
    expect(whole?.tracks, hasLength(2));
    expect(manager.collectionOf([paths.first]), isNull);
    expect(manager.collectionOf(const []), isNull);
    expect(manager.collectionOf(["/music/a.mp3"]), isNull);
  });

  test(
    "a subscription is told from the episodes of a feed on this device",
    () async {
      final manager = LibrarySourceManager(
        store: settings,
        local: MediaLibrary(readTags: (files) async => const []),
        credentials: _MemoryStore(),
      );
      addTearDown(manager.dispose);
      final first = await manager.addPodcast(
        name: "First",
        feed: "${address()}/feed.xml",
      );
      final second = await manager.addPodcast(
        name: "Second",
        feed: "${address()}/feed.xml",
      );
      final shelf = await manager.addAudiobookshelf(
        name: "Shelf",
        server: address(),
        token: "abs-token",
      );
      final one = SourceLocation.build(first.id, "http://audio/one.mp3");
      final other = SourceLocation.build(second.id, "http://audio/one.mp3");
      expect(manager.subscriptionOf([one])?.id, first.id);
      // Some episodes of a feed are enough: a podcast filtered by what was
      // listened to is still the same subscription.
      expect(manager.subscriptionOf([one, one])?.id, first.id);
      expect(manager.subscriptionOf([one, other]), isNull);
      expect(manager.subscriptionOf(const []), isNull);
      expect(manager.subscriptionOf(["/music/a.mp3"]), isNull);
      // A server's podcasts are not subscriptions of this device.
      expect(
        manager.subscriptionOf([SourceLocation.build(shelf.id, "item1")]),
        isNull,
      );
      await manager.remove(first.id);
      expect(manager.subscriptionOf([one]), isNull);
    },
  );

  test("the manager subscribes, lists and plays a podcast", () async {
    final manager = LibrarySourceManager(
      store: settings,
      local: MediaLibrary(readTags: (files) async => const []),
      credentials: _MemoryStore(),
    );
    addTearDown(manager.dispose);
    final config = await manager.addPodcast(
      name: "",
      feed: "${address()}/feed.xml",
    );
    expect(config.name, "Show");
    await manager.open(config.id);
    expect(manager.errorOf(config.id), isNull);
    final section = manager.sections(localLabel: "Local").last;
    expect(section.kind, LibrarySourceKind.podcasts);
    expect(section.sources.single.library!.tracks, hasLength(2));
    final location = SourceLocation.build(config.id, "http://audio/one.mp3");
    expect(await manager.resolve(location), "http://audio/one.mp3");

    final abs = await manager.addAudiobookshelf(
      name: "Books",
      server: address(),
      token: "abs-token",
    );
    expect(abs.type, RemoteSourceType.audiobookshelf);
    await expectLater(
      manager.addAudiobookshelf(name: "x", server: address(), token: "no"),
      throwsA(isA<RemoteAuthException>()),
    );
    expect(manager.remotes, hasLength(2));
  });

  group("choosing where a podcast subscription goes", () {
    late _MemoryStore store;
    late LibrarySourceManager manager;

    setUp(() {
      store = _MemoryStore();
      manager = LibrarySourceManager(
        store: settings,
        local: MediaLibrary(readTags: (files) async => const []),
        credentials: store,
      );
      addTearDown(manager.dispose);
    });

    test(
      "only remotes with a saved sign-in that can subscribe are offered",
      () async {
        // A podcast feed cannot subscribe others: it is not a subscriber.
        await manager.addPodcast(name: "Show", feed: "${address()}/feed.xml");
        expect(await manager.podcastSubscribers(), isEmpty);
        final abs = await manager.addAudiobookshelf(
          name: "Books",
          server: address(),
          token: "abs-token",
        );
        expect(await manager.podcastSubscribers(), [abs]);
      },
    );

    test("a subscription goes to the server's podcast library", () async {
      final abs = await manager.addAudiobookshelf(
        name: "Books",
        server: address(),
        token: "abs-token",
      );
      // No name: the title comes from the feed itself.
      await manager.subscribePodcast(
        id: abs.id,
        name: "",
        feed: "${address()}/feed.xml",
      );
      expect(subscriptions, hasLength(1));
      final post = subscriptions.single;
      expect(post["libraryId"], "p");
      expect(post["folderId"], "pf");
      expect(post["path"], "/podcasts/Show");
      final media = post["media"] as Map<String, dynamic>;
      final metadata = media["metadata"] as Map<String, dynamic>;
      expect(metadata["feedUrl"], "${address()}/feed.xml");
      expect(metadata["title"], "Show");
    });

    test("the source shows the subscription without waiting", () async {
      final abs = await manager.addAudiobookshelf(
        name: "Books",
        server: address(),
        token: "abs-token",
      );
      var changes = 0;
      manager.addListener(() => changes++);
      await manager.subscribePodcast(
        id: abs.id,
        name: "",
        feed: "${address()}/feed.xml",
      );
      // The source was loaded by the refresh that followed.
      expect(changes, greaterThan(0));
      final podcasts = manager
          .sections(localLabel: "L")
          .where((section) => section.kind == LibrarySourceKind.podcasts)
          .single;
      expect(podcasts.sources.single.library!.tracks, hasLength(1));
    });

    test("a missing source or a lost sign-in stops the subscription", () async {
      final abs = await manager.addAudiobookshelf(
        name: "Books",
        server: address(),
        token: "abs-token",
      );
      await expectLater(
        manager.subscribePodcast(
          id: "gone",
          name: "Show",
          feed: "${address()}/feed.xml",
        ),
        throwsA(
          isA<SourceException>().having(
            (e) => e.failure.problem,
            "problem",
            SourceProblem.sourceRemoved,
          ),
        ),
      );
      store.logins.remove("source:${abs.id}");
      await expectLater(
        manager.subscribePodcast(
          id: abs.id,
          name: "Show",
          feed: "${address()}/feed.xml",
        ),
        throwsA(
          isA<SourceException>().having(
            (e) => e.failure.problem,
            "problem",
            SourceProblem.noSavedPassword,
          ),
        ),
      );
      expect(subscriptions, isEmpty);
    });
  });

  group("playback progress", () {
    late MemoryTagCache store;
    late LibrarySourceManager manager;

    setUp(() {
      store = MemoryTagCache();
      manager = LibrarySourceManager(
        store: settings,
        local: MediaLibrary(readTags: (files) async => const []),
        credentials: _MemoryStore(),
        progressStore: () => store,
      );
      addTearDown(manager.dispose);
    });

    test("is kept here for a feed, shown, and offered for resuming", () async {
      final config = await manager.addPodcast(
        name: "",
        feed: "${address()}/feed.xml",
      );
      await manager.open(config.id);
      final location = SourceLocation.build(config.id, "http://audio/two.mp3");
      expect(await manager.resumePosition(location), isNull);

      await manager.saveProgress(
        location,
        const Duration(minutes: 31),
        const Duration(seconds: 3723),
      );
      final library = manager
          .sections(localLabel: "L")
          .last
          .sources
          .single
          .library!;
      expect(library.tagsOf(location)!.progress, closeTo(0.5, 0.01));
      expect(
        await manager.resumePosition(location),
        const Duration(minutes: 31),
      );

      // The last seconds count as heard.
      await manager.saveProgress(
        location,
        const Duration(seconds: 3720),
        const Duration(seconds: 3723),
      );
      expect(library.tagsOf(location)!.progress, 1);
      expect(await manager.resumePosition(location), isNull);

      // Loaded again, the saved progress is on the tracks.
      await manager.reload(config.id);
      expect(
        manager
            .sections(localLabel: "L")
            .last
            .sources
            .single
            .library!
            .tagsOf(location)!
            .progress,
        1,
      );
    });

    test("episodes are marked played and unplayed", () async {
      final config = await manager.addPodcast(
        name: "",
        feed: "${address()}/feed.xml",
      );
      await manager.open(config.id);
      final one = SourceLocation.build(config.id, "http://audio/one.mp3");
      final two = SourceLocation.build(config.id, "http://audio/two.mp3");
      expect(manager.isPodcast(one), isTrue);
      expect(manager.isPodcast("/music/a.mp3"), isFalse);
      expect(LibrarySourceManager.sourcesOf([one, two, "x"]), {config.id});
      final library = manager
          .sections(localLabel: "L")
          .last
          .sources
          .single
          .library!;
      await manager.markPlayed([one, two], played: true);
      expect(library.tagsOf(one)!.progress, 1);
      expect(library.tagsOf(two)!.progress, 1);
      expect(await manager.resumePosition(one), isNull);
      await manager.markPlayed([two], played: false);
      expect(library.tagsOf(two)!.progress, 0);
      expect(library.tagsOf(one)!.progress, 1);
      expect(store.progress[two]!.finished, isFalse);
    });

    test("is sent to Audiobookshelf as well", () async {
      final abs = await manager.addAudiobookshelf(
        name: "Books",
        server: address(),
        token: "abs-token",
      );
      final location = SourceLocation.build(abs.id, "item1|99");
      await manager.saveProgress(
        location,
        const Duration(seconds: 5),
        const Duration(seconds: 100),
      );
      expect(patches.single["currentTime"], 5);
      expect(store.progress[location]!.position, const Duration(seconds: 5));
    });
  });

  test("the SQLite store keeps progress by location", () async {
    final dir = Directory.systemTemp.createTempSync("progress_db");
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = "${dir.path}/tags.sqlite";
    final first = await SqliteTagCache.open(path);
    await first.saveProgress(
      "amped-source://a/one",
      const PlaybackProgress(Duration(seconds: 5), Duration(seconds: 50)),
    );
    await first.saveProgress(
      "amped-source://a/one",
      const PlaybackProgress(
        Duration(seconds: 50),
        Duration(seconds: 50),
        finished: true,
      ),
    );
    await first.saveProgress(
      "amped-source://b/two",
      const PlaybackProgress(Duration(seconds: 1), Duration(seconds: 2)),
    );
    await first.close();
    final second = await SqliteTagCache.open(path);
    addTearDown(second.close);
    final rows = await second.progressWithPrefix("amped-source://a/");
    expect(rows.keys, ["amped-source://a/one"]);
    expect(rows.values.single.finished, isTrue);
    expect(rows.values.single.fraction, 1);
  });

  group("background refresh", () {
    late LibrarySourceManager manager;
    late List<String> announced;

    setUp(() {
      announced = [];
      manager =
          LibrarySourceManager(
              store: settings,
              local: MediaLibrary(readTags: (files) async => const []),
              credentials: _MemoryStore(),
            )
            ..onNewEpisodes = (source, episodes) => announced.add(
              "$source: ${episodes.map((e) => e.title).join(", ")}",
            );
      addTearDown(manager.dispose);
    });

    MediaLibrary shown() =>
        manager.sections(localLabel: "L").last.sources.single.library!;

    test("adds new episodes quietly and says so", () async {
      final config = await manager.addPodcast(
        name: "",
        feed: "${address()}/feed.xml",
      );
      await manager.open(config.id);
      var changes = 0;
      manager.addListener(() => changes++);
      // Nothing new: nothing said, nothing redrawn.
      await manager.refreshPodcasts();
      expect(announced, isEmpty);
      expect(changes, 0);
      expect(shown().tracks, hasLength(2));

      feedBody = _feed.replaceFirst(
        "<item>\n    <title>Two</title>",
        "<item><title>Three</title> "
            '<enclosure url="http://audio/three.mp3" type="audio/mpeg"/> '
            "</item>\n  <item>\n    <title>Two</title>",
      );
      await manager.refreshPodcasts();
      expect(shown().tracks, hasLength(3));
      expect(announced, ["Show: Three"]);
      expect(changes, 1);
      // The same feed again says nothing more.
      await manager.refreshPodcasts();
      expect(announced, hasLength(1));
    });

    test("a podcast set not to notify still gets its new episodes", () async {
      final config = await manager.addPodcast(
        name: "",
        feed: "${address()}/feed.xml",
        settings: const SourceSettings(notifyNewEpisodes: false),
      );
      await manager.open(config.id);
      feedBody = _feed.replaceFirst(
        "<item>\n    <title>Two</title>",
        "<item><title>Three</title> "
            '<enclosure url="http://audio/three.mp3" type="audio/mpeg"/> '
            "</item>\n  <item>\n    <title>Two</title>",
      );
      await manager.refreshPodcasts();
      expect(shown().tracks, hasLength(3));
      expect(announced, isEmpty);
      expect(
        SourceSettings.fromJson(
          const SourceSettings(notifyNewEpisodes: false).toJson(),
          const SourceSettings(),
        ).notifyNewEpisodes,
        isFalse,
      );
    });

    test("loads a source nobody opened without calling it all new", () async {
      await manager.addPodcast(name: "", feed: "${address()}/feed.xml");
      expect(shown().tracks, isEmpty);
      await manager.refreshPodcasts();
      expect(shown().tracks, hasLength(2));
      expect(announced, isEmpty);
    });

    test("a feed that fails leaves the list as it was", () async {
      final config = await manager.addPodcast(
        name: "",
        feed: "${address()}/feed.xml",
      );
      await manager.open(config.id);
      feedBody = "not a feed";
      await manager.refreshPodcasts();
      expect(shown().tracks, hasLength(2));
      expect(announced, isEmpty);
    });

    test("refreshDue looks only at background sources that are due", () async {
      final background = await manager.addPodcast(
        name: "Background",
        feed: "${address()}/feed.xml",
      );
      await manager.addPodcast(
        name: "Startup",
        feed: "${address()}/feed.xml",
        settings: const SourceSettings(refreshInBackground: false),
      );
      await manager.addPodcast(
        name: "Off",
        feed: "${address()}/feed.xml",
        settings: const SourceSettings.music(),
      );
      expect(manager.backgroundRefreshed.map((c) => c.id), [background.id]);
      final start = DateTime(2026, 12, 10, 8);
      // Never refreshed: due.
      expect(await manager.refreshDue(now: start), 1);
      // Just refreshed: not due, until the interval (15 minutes) has passed.
      expect(await manager.refreshDue(now: start), 0);
      expect(
        await manager.refreshDue(now: start.add(const Duration(minutes: 5))),
        0,
      );
    });

    test("keeps going on a timer until disposed", () async {
      final config = await manager.addPodcast(
        name: "",
        feed: "${address()}/feed.xml",
      );
      await manager.open(config.id);
      manager.startRefreshing(
        firstAfter: const Duration(milliseconds: 20),
        every: const Duration(milliseconds: 50),
      );
      feedBody = _feed.replaceFirst(
        "<item>\n    <title>Two</title>",
        "<item><title>Four</title> "
            '<enclosure url="http://audio/four.mp3" type="audio/mpeg"/> '
            "</item>\n  <item>\n    <title>Two</title>",
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(announced, ["Show: Four"]);
    });
  });

  test("plainText takes the markup out", () {
    expect(plainText(null), isNull);
    expect(plainText("  <p> </p> "), isNull);
    expect(plainText("a<br/>b&nbsp;c &lt;d&gt;"), "a\nb c <d>");
    expect(plainText("<p>one</p>\n\n\n<p>two   words</p>"), "one\n\ntwo words");
  });

  group("source settings", () {
    test("podcasts refresh by default and music sources do not", () {
      expect(SourceSettings.usualFor(podcast: true).refreshes, isTrue);
      expect(SourceSettings.usualFor(podcast: false).refreshes, isFalse);
      expect(const SourceSettings().completion.percent, 90);
      expect(
        RemoteSourceConfig(
          id: "a",
          type: RemoteSourceType.audiobookshelf,
          name: "n",
          server: "s",
          user: "u",
        ).settings.refreshes,
        isTrue,
      );
      expect(
        RemoteSourceConfig(
          id: "a",
          type: RemoteSourceType.navidrome,
          name: "n",
          server: "s",
          user: "u",
        ).settings.refreshes,
        isFalse,
      );
    });

    test("survive being saved, and bad ones are brought into range", () {
      const changed = SourceSettings(
        refreshAtStartup: false,
        refreshWhileRunning: false,
        refreshInBackground: false,
        refreshEvery: Duration(hours: 2),
        refreshFirst: Duration(minutes: 5),
        completion: PodcastCompletion(
          mode: CompletionMode.remaining,
          percent: 95,
          remaining: Duration(minutes: 2),
        ),
      );
      final config = RemoteSourceConfig(
        id: "a",
        type: RemoteSourceType.podcast,
        name: "n",
        server: "s",
        user: "u",
        settings: changed,
      );
      expect(RemoteSourceConfig.fromJson(config.toJson()).settings, changed);
      // A source saved before there were settings has the usual ones.
      final old = config.toJson()..remove("settings");
      expect(
        RemoteSourceConfig.fromJson(old).settings,
        SourceSettings.usualFor(podcast: true),
      );
      // Less than the least share, or a zero interval, by hand.
      final bad = config.toJson();
      (bad["settings"] as Map<String, dynamic>)["refreshMinutes"] = 0;
      ((bad["settings"] as Map<String, dynamic>)["completion"]
              as Map<String, dynamic>)["percent"] =
          10;
      final loaded = RemoteSourceConfig.fromJson(bad).settings;
      expect(loaded.refreshEvery, const Duration(minutes: 15));
      expect(loaded.completion.percent, PodcastCompletion.minPercent);
      expect(PodcastCompletion.minPercent, 75);
    });

    test("an episode counts as played by percentage or by time left", () {
      const percent = PodcastCompletion();
      expect(percent.isCompletedAt(0.89, null), isFalse);
      expect(percent.isCompletedAt(0.9, null), isTrue);
      expect(
        percent.isCompleted(
          position: const Duration(minutes: 54),
          duration: const Duration(minutes: 60),
        ),
        isTrue,
      );
      expect(
        percent.isCompleted(
          position: const Duration(minutes: 53),
          duration: const Duration(minutes: 60),
        ),
        isFalse,
      );
      // Never under the least share, whatever was saved.
      expect(
        const PodcastCompletion(percent: 10).isCompletedAt(0.5, null),
        isFalse,
      );
      const left = PodcastCompletion(
        mode: CompletionMode.remaining,
        remaining: Duration(minutes: 2),
      );
      expect(
        left.isCompleted(
          position: const Duration(minutes: 58),
          duration: const Duration(minutes: 60),
        ),
        isTrue,
      );
      expect(
        left.isCompleted(
          position: const Duration(minutes: 57),
          duration: const Duration(minutes: 60),
        ),
        isFalse,
      );
      // 95% of an hour leaves three minutes; of 20 minutes, one.
      expect(left.isCompletedAt(0.95, const Duration(minutes: 60)), isFalse);
      expect(left.isCompletedAt(0.95, const Duration(minutes: 20)), isTrue);
      // Without a length, only the very end counts.
      expect(left.isCompletedAt(0.99, null), isFalse);
      expect(left.isCompletedAt(1, null), isTrue);
    });

    test("each source refreshes as its own settings say", () async {
      final announced = <String>[];
      final manager =
          LibrarySourceManager(
              store: settings,
              local: MediaLibrary(readTags: (files) async => const []),
              credentials: _MemoryStore(),
            )
            ..onNewEpisodes = (source, episodes) => announced.add(
              "$source: ${episodes.map((e) => e.title).join()}",
            );
      addTearDown(manager.dispose);
      final config = await manager.addPodcast(
        name: "",
        feed: "${address()}/feed.xml",
        settings: const SourceSettings.music(),
      );
      await manager.open(config.id);
      feedBody = _feed.replaceFirst(
        "<item>\n    <title>Two</title>",
        "<item><title>Five</title> "
            '<enclosure url="http://audio/five.mp3" type="audio/mpeg"/> '
            "</item>\n  <item>\n    <title>Two</title>",
      );
      manager.startRefreshing(firstAfter: const Duration(milliseconds: 10));
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(announced, isEmpty);
      // Turned on in the source's settings: the next start looks at it.
      await manager.edit(config.id, settings: const SourceSettings());
      expect(manager.remotes.single.settings.refreshes, isTrue);
      manager.startRefreshing(firstAfter: const Duration(milliseconds: 10));
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(announced, ["Show: Five"]);
    });

    test(
      "an episode played as far as counts is not offered for resuming",
      () async {
        final store = MemoryTagCache();
        final manager = LibrarySourceManager(
          store: settings,
          local: MediaLibrary(readTags: (files) async => const []),
          credentials: _MemoryStore(),
          progressStore: () => store,
        );
        addTearDown(manager.dispose);
        final config = await manager.addPodcast(
          name: "",
          feed: "${address()}/feed.xml",
        );
        await manager.open(config.id);
        final location = SourceLocation.build(
          config.id,
          "http://audio/two.mp3",
        );
        const length = Duration(seconds: 3723);
        Future<Duration?> resume(double fraction) async {
          await manager.saveProgress(
            location,
            length * fraction,
            length,
          );
          return manager.resumePosition(location);
        }

        // 90% is the usual: 80% is resumed, 95% is played.
        expect(await resume(0.8), isNotNull);
        expect(await resume(0.95), isNull);
        // Stricter, in the source's settings.
        await manager.edit(
          config.id,
          settings: const SourceSettings(
            completion: PodcastCompletion(percent: 100),
          ),
        );
        expect(await resume(0.95), isNotNull);
        // By time left instead: ten minutes of a 62-minute episode.
        await manager.edit(
          config.id,
          settings: const SourceSettings(
            completion: PodcastCompletion(
              mode: CompletionMode.remaining,
              remaining: Duration(minutes: 10),
            ),
          ),
        );
        expect(await resume(0.8), isNotNull);
        expect(await resume(0.9), isNull);
      },
    );
  });
}
