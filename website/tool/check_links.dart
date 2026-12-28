// Fails when a link the site can't afford to have broken doesn't resolve. CI
// runs it wherever it builds the site: `dart run tool/check_links.dart`.
import "dart:convert";
import "dart:io";

import "package:amped_website/common/links.dart";

/// A link the site has, the text its page must hold, and what to take out of
/// the site if the link is dead.
typedef _Link = ({String name, String url, String text, String remedy});

const List<_Link> _links = [
  (
    name: "webOS App Museum listing",
    url: Links.webOsMuseum,
    // The Museum answers 200 for an app it doesn't have, so the status alone
    // can't tell.
    text: "<title>Amped - webOS App Museum</title>",
    remedy:
        "Remove the whole webOS release section: delete `Download.webOs,` from "
        "lib/common/download/release.dart, which takes the platform, its button, "
        "its note and its row off the page. Then delete the code left unused, and "
        "both links from tool/check_links.dart.",
  ),
  (
    name: "webOS source branch",
    url: Links.webOsSource,
    text: "",
    remedy:
        "Remove the link to the branch: the sentence about its source in "
        "lib/home/hero/downloads/webos_museum.dart, Links.webOsSource, and its "
        "entry in tool/check_links.dart.",
  ),
];

const int _attempts = 3;

Future<void> main() async {
  final HttpClient client = HttpClient()..connectionTimeout = const Duration(seconds: 20);

  for (final _Link link in _links) {
    ({String reason, bool dead})? problem;
    for (int attempt = 1; attempt <= _attempts; attempt++) {
      problem = await _problem(client, link.url, link.text);
      if (problem == null) break;
      if (attempt < _attempts) await Future<void>.delayed(Duration(seconds: 5 * attempt));
    }

    if (problem == null) {
      stdout.writeln("OK ${link.url}");
      continue;
    }

    // Only a page that says it isn't there is dead. Anything else may pass.
    final String note = problem.dead
        ? "Dead link: the ${link.name}, ${link.url} (${problem.reason}). ${link.remedy}"
        : "Couldn't check the ${link.name}, ${link.url} (${problem.reason}). "
              "This may be temporary: run the job again before removing anything.";
    // `::error::` puts the note on the run's summary page in GitHub Actions.
    stdout.writeln("::error::$note");
    exitCode = 1;
  }

  client.close();
}

/// Why [url] doesn't resolve to a page holding [text], or `null` when it does.
/// It is dead when the server says there is no such page.
Future<({String reason, bool dead})?> _problem(HttpClient client, String url, String text) async {
  try {
    final HttpClientRequest request = await client.getUrl(Uri.parse(url));
    final HttpClientResponse response = await request.close().timeout(const Duration(seconds: 30));
    final String body = await response.transform(const Utf8Decoder(allowMalformed: true)).join();

    final int status = response.statusCode;
    if (status != HttpStatus.ok) {
      return (reason: "HTTP $status", dead: status == HttpStatus.notFound || status == HttpStatus.gone);
    }
    if (!body.contains(text)) return (reason: "the page doesn't have $text", dead: true);

    return null;
  } on Exception catch (e) {
    return (reason: "$e", dead: false);
  }
}
