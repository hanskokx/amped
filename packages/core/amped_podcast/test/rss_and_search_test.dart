import "dart:convert";
import "dart:io";

import "package:amped_podcast/amped_podcast.dart";
import "package:test/test.dart";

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

void main() {
  late HttpServer http;
  String address() => "http://127.0.0.1:${http.port}";

  setUp(() async {
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) {
      final response = request.response;
      switch (request.uri.path) {
        case "/feed.xml":
          response
            ..write(_feed)
            ..close();
        case "/search":
          response
            ..write(
              jsonEncode({
                "results": [
                  {
                    "collectionName": "Found",
                    "feedUrl": "http://x/feed",
                    "artworkUrl600": "http://x/a.jpg",
                  },
                  {"collectionName": "No feed"},
                ],
              }),
            )
            ..close();
        default:
          response
            ..statusCode = HttpStatus.notFound
            ..close();
      }
    });
  });

  tearDown(() => http.close(force: true));

  test("an RSS feed becomes a podcast with episodes and images", () async {
    final client = RssClient(feed: "${address()}/feed.xml");
    final podcast = await client.podcast();
    client.close();
    expect(podcast.title, "Show");
    expect(podcast.image, "http://img/show.jpg");
    expect(podcast.episodes.map((e) => e.title), ["Two", "One"]);
    expect(podcast.episodes.first.duration, const Duration(seconds: 3723));
    expect(podcast.episodes.first.published, DateTime.utc(2023, 1, 3, 10));
    final tracks = podcast.tracks((e) => e.id);
    expect(tracks.first.imageUrl, "http://img/two.jpg");
    expect(tracks.last.imageUrl, "http://img/show.jpg");
    expect(tracks.last.duration, const Duration(seconds: 90));
    expect(tracks.first.album, "Show");
    expect(tracks.first.artist, "Host");
    // What the episode and the show are about, as plain text.
    expect(tracks.first.description, "Hello & world\nSecond.");
    expect(tracks.last.description, isNull);
    expect(tracks.first.showDescription, "About the show.");
  });

  test("something that is not a feed is refused", () {
    expect(
      () => RssClient.parse("<html/>"),
      throwsA(isA<PodcastException>()),
    );
    expect(RssClient.normalizeFeed("feed://a.b/x"), "http://a.b/x");
    expect(RssClient.normalizeFeed("a.b/x"), "https://a.b/x");
  });

  test("iTunes search keeps results that have a feed", () async {
    final search = ItunesSearch(base: address());
    final results = await search.search("found");
    search.close();
    expect(results.single.name, "Found");
    expect(results.single.feed, "http://x/feed");
    expect(results.single.image, "http://x/a.jpg");
  });
}
