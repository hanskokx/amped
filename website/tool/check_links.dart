// Fails when a link the site can't afford to have broken doesn't resolve. CI
// runs it wherever it builds the site: `dart run tool/check_links.dart`.
import "dart:convert";
import "dart:io";

import "package:amped_website/common/links.dart";

/// Each link, with text its page must hold. The App Museum answers 200 for an
/// app it doesn't have, so the status alone can't tell.
const Map<String, String> _links = {
  Links.webOsMuseum: "<title>Amped - webOS App Museum</title>",
  Links.webOsSource: "",
};

const int _attempts = 3;

Future<void> main() async {
  final HttpClient client = HttpClient()..connectionTimeout = const Duration(seconds: 20);

  for (final MapEntry(key: url, value: text) in _links.entries) {
    String? problem;
    for (int attempt = 1; attempt <= _attempts; attempt++) {
      problem = await _problem(client, url, text);
      if (problem == null) break;
      if (attempt < _attempts) await Future<void>.delayed(Duration(seconds: 5 * attempt));
    }

    if (problem == null) {
      stdout.writeln("OK $url");
    } else {
      stderr.writeln("Broken link $url: $problem");
      exitCode = 1;
    }
  }

  client.close();
}

/// Why [url] doesn't resolve to a page holding [text], or `null` when it does.
Future<String?> _problem(HttpClient client, String url, String text) async {
  try {
    final HttpClientRequest request = await client.getUrl(Uri.parse(url));
    final HttpClientResponse response = await request.close().timeout(const Duration(seconds: 30));
    final String body = await response.transform(const Utf8Decoder(allowMalformed: true)).join();

    if (response.statusCode != HttpStatus.ok) return "HTTP ${response.statusCode}";
    if (!body.contains(text)) return "the page doesn't have $text";

    return null;
  } on Exception catch (e) {
    return "$e";
  }
}
