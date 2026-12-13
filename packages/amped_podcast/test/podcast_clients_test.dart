import "dart:convert";
import "dart:io";

import "package:amped_media_source/amped_media_source.dart";
import "package:amped_podcast/amped_podcast.dart";
import "package:test/test.dart";

const _feed = """
<rss xmlns:itunes="http://www.itunes.com/dtds/podcast-1.0.dtd"
     xmlns:content="http://purl.org/rss/1.0/modules/content/">
  <channel>
    <title>Show</title>
    <itunes:author>Host</itunes:author>
    <description>&lt;b&gt;Hi&lt;/b&gt; there</description>
    <image><url>http://img/show.png</url></image>
    <item>
      <title>Two</title>
      <pubDate>Tue, 03 Jan 2023 10:00:00 +0000</pubDate>
      <itunes:duration>1:02:03</itunes:duration>
      <itunes:image href="http://img/two.png"/>
      <content:encoded><![CDATA[<p>Full text</p>]]></content:encoded>
      <enclosure url="http://audio/two.mp3"/>
    </item>
    <item>
      <pubDate>Mon, 02 Jan 2023 10:00</pubDate>
      <itunes:duration>90</itunes:duration>
      <itunes:summary>Summary only</itunes:summary>
      <enclosure url="http://audio/one.mp3"/>
    </item>
    <item><title>No audio</title></item>
    <item>
      <title>Odd date</title>
      <pubDate>garbage</pubDate>
      <itunes:duration>x:y</itunes:duration>
      <enclosure url="http://audio/odd.mp3"/>
    </item>
    <item>
      <title>Bad month</title>
      <pubDate>01 Foo 2023 10:00</pubDate>
      <enclosure url="http://audio/foo.mp3"/>
    </item>
  </channel>
</rss>
""";

void main() {
  late HttpServer http;
  late int status;
  late String body;
  late Map<String, String> sent;
  String address() => "http://127.0.0.1:${http.port}";

  setUp(() async {
    status = 200;
    body = _feed;
    sent = {};
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) async {
      sent["method"] = request.method;
      sent["body"] = await utf8.decoder.bind(request).join();
      sent["agent"] = request.headers.value("user-agent") ?? "";
      request.response
        ..statusCode = status
        ..write(body);
      await request.response.close();
    });
  });
  tearDown(() => http.close(force: true));

  group("RssClient", () {
    test("reads the show and its episodes, numbered oldest first", () {
      final podcast = RssClient.parse(_feed);
      expect(podcast.title, "Show");
      expect(podcast.author, "Host");
      expect(podcast.description, "Hi there");
      expect(podcast.image, "http://img/show.png");
      expect(podcast.episodes.map((e) => e.audioUrl), [
        "http://audio/two.mp3",
        "http://audio/one.mp3",
        "http://audio/odd.mp3",
        "http://audio/foo.mp3",
      ]);
      final two = podcast.episodes.first;
      expect(two.title, "Two");
      expect(two.duration, const Duration(hours: 1, minutes: 2, seconds: 3));
      expect(two.published, DateTime.utc(2023, 1, 3, 10));
      expect(two.image, "http://img/two.png");
      expect(two.description, "Full text");
      final one = podcast.episodes[1];
      expect(one.title, "http://audio/one.mp3");
      expect(one.duration, const Duration(seconds: 90));
      expect(one.description, "Summary only");
      expect(podcast.episodes[2].published, isNull);
      expect(podcast.episodes[2].duration, isNull);
      expect(podcast.episodes[3].published, isNull);
    });

    test("turns episodes into tracks of one album", () {
      final podcast = RssClient.parse(_feed);
      final tracks = podcast.tracks((e) => "p:${e.id}");
      expect(tracks.first.path, "p:http://audio/two.mp3");
      expect(tracks.first.album, "Show");
      expect(tracks.first.artist, "Host");
      expect(tracks.first.genres, ["Podcast"]);
      expect(tracks.first.imageUrl, "http://img/two.png");
      expect(tracks[1].imageUrl, "http://img/show.png");
      expect(tracks.first.showDescription, "Hi there");
      final numbered = podcast.episodes.first.numbered(9);
      expect(numbered.number, 9);
      expect(numbered.title, "Two");
    });

    test("falls back to a plain title and itunes images", () {
      final podcast = RssClient.parse(
        '<rss xmlns:itunes="x"><channel>'
        '<itunes:image href="http://img/c.png"/>'
        "<itunes:summary>Sum</itunes:summary></channel></rss>",
      );
      expect(podcast.title, "Podcast");
      expect(podcast.image, "http://img/c.png");
      expect(podcast.description, "Sum");
      expect(podcast.episodes, isEmpty);
      expect(podcast.tracks((e) => e.id), isEmpty);
    });

    test("refuses what is not a feed", () {
      expect(() => RssClient.parse("<nope"), throwsA(isA<PodcastException>()));
      expect(
        () => RssClient.parse("<html/>"),
        throwsA(isA<PodcastException>()),
      );
    });

    test("tidies feed addresses and durations", () {
      expect(RssClient.normalizeFeed("feed://a.com/x"), "http://a.com/x");
      expect(RssClient.normalizeFeed(" a.com/x "), "https://a.com/x");
      expect(RssClient.normalizeFeed("http://a.com"), "http://a.com");
      expect(RssClient.normalizeFeed(""), "");
      expect(RssClient.parseDuration(null), isNull);
      expect(
        RssClient.parseDuration("12:30"),
        const Duration(minutes: 12, seconds: 30),
      );
      expect(RssClient.parseDuration("1:2:3:4"), isNull);
    });

    test("fetches the feed from a server", () async {
      final client = RssClient(feed: "${address()}/feed.xml");
      expect((await client.podcast()).title, "Show");
      expect(sent["agent"], "Amped");
      client.close();
    });
  });

  group("fetching", () {
    test("a refusal says what the server said, else it is plain", () async {
      status = 401;
      body = '{"message": "Go away"}';
      final client = HttpClient();
      addTearDown(() => client.close(force: true));
      await expectLater(
        fetchText(client, Uri.parse(address())),
        throwsA(
          isA<RemoteAuthException>().having((e) => e.message, "m", "Go away"),
        ),
      );
      body = "";
      await expectLater(
        fetchText(client, Uri.parse(address())),
        throwsA(isA<RemoteAuthException>()),
      );
    });

    test("another failure is a podcast exception", () async {
      status = 500;
      body = "";
      final client = HttpClient();
      addTearDown(() => client.close(force: true));
      await expectLater(
        fetchText(client, Uri.parse(address())),
        throwsA(isA<PodcastException>()),
      );
    });

    test("an unreachable server is reported", () async {
      final port = http.port;
      await http.close(force: true);
      final client = HttpClient();
      addTearDown(() => client.close(force: true));
      await expectLater(
        fetchText(client, Uri.parse("http://127.0.0.1:$port")),
        throwsA(isA<PodcastException>()),
      );
      await expectLater(
        sendJson("POST", Uri.parse("http://127.0.0.1:$port"), {}),
        throwsA(isA<PodcastException>()),
      );
      http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    });
  });

  group("sendJson", () {
    test("sends the body and returns the answer", () async {
      body = "done";
      final answer = await sendJson(
        "PATCH",
        Uri.parse(address()),
        {"a": 1},
        headers: {"X-Test": "1"},
      );
      expect(answer, "done");
      expect(sent["method"], "PATCH");
      expect(jsonDecode(sent["body"]!), {"a": 1});
    });

    test("reports refusals and failures", () async {
      status = 403;
      body = '{"error": "Nope"}';
      await expectLater(
        sendJson("POST", Uri.parse(address()), {}),
        throwsA(isA<RemoteAuthException>()),
      );
      body = "";
      await expectLater(
        sendJson("POST", Uri.parse(address()), {}),
        throwsA(isA<RemoteAuthException>()),
      );
      status = 500;
      await expectLater(
        sendJson("POST", Uri.parse(address()), {}),
        throwsA(isA<PodcastException>()),
      );
    });
  });

  group("ItunesSearch", () {
    test("lists podcasts that have a feed and a name", () async {
      body = jsonEncode({
        "results": [
          {
            "collectionName": "A",
            "feedUrl": "http://a/feed",
            "artworkUrl600": "i",
          },
          {"collectionName": "no feed"},
          "odd",
        ],
      });
      final search = ItunesSearch(base: address());
      final results = await search.search(" jazz ");
      expect(results.single.name, "A");
      expect(results.single.feed, "http://a/feed");
      expect(results.single.image, "i");
      expect(await search.search("  "), isEmpty);
      body = "{}";
      expect(await search.search("x"), isEmpty);
      body = "[1]";
      await expectLater(search.search("x"), throwsA(isA<PodcastException>()));
      search.close();
    });
  });

  group("RssRemote", () {
    test("loads one page and answers covers from the feed", () async {
      final remote = RssRemote(
        SourceConnection(id: "rss", server: "${address()}/f", user: ""),
      );
      await remote.check();
      final pages = <TrackTags>[];
      await remote.load(pages.addAll, () => false);
      expect(pages, hasLength(4));
      expect(
        pages.first.path,
        SourceLocation.build("rss", "http://audio/two.mp3"),
      );
      final skipped = <TrackTags>[];
      await remote.load(skipped.addAll, () => true);
      expect(skipped, isEmpty);
      await remote.loadVideos((_) => fail("none"), () => false);
      expect(
        await remote.coverUrl("http://audio/two.mp3"),
        "http://img/two.png",
      );
      expect(
        await remote.coverUrl("http://audio/one.mp3"),
        "http://img/show.png",
      );
      expect(await remote.coverUrl("unknown"), "http://img/show.png");
      expect(remote.streamUrl("http://audio/x.mp3"), "http://audio/x.mp3");
      remote.close();
    });
  });

  test("plain text drops tags and decodes entities", () {
    expect(plainText(null), isNull);
    expect(
      plainText("<p>a</p><p>b &amp; c</p>\n\n\n\nd&nbsp;e"),
      "a\nb & c\n\nd e",
    );
    expect(plainText("  <br/> "), isNull);
  });
}
