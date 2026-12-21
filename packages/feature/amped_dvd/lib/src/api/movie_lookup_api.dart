import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:amped_core/amped_core.dart";
import "package:amped_tags/amped_tags.dart" show lookupUserAgent;

import "../classes/movie_match.dart";

/// What a web service answered.
class DvdHttpResponse {
  const DvdHttpResponse(this.statusCode, this.body);

  final int statusCode;
  final Uint8List body;
}

/// Gets [uri] (following redirects) with Amped's User-Agent.
typedef DvdHttp = Future<DvdHttpResponse> Function(Uri uri);

/// [DvdHttp] over `dart:io`. The User-Agent names the app and nothing about
/// the user, as Wikipedia asks of a client.
Future<DvdHttpResponse> ioDvdHttp(Uri uri) async {
  final client = HttpClient()
    ..userAgent = lookupUserAgent
    ..connectionTimeout = const Duration(seconds: 15);
  try {
    final request = await client.getUrl(uri);
    request.headers.set(HttpHeaders.acceptHeader, "application/json, */*");
    final response = await request.close().timeout(
      const Duration(seconds: 30),
    );
    final body = BytesBuilder(copy: false);
    await response.forEach(body.add).timeout(const Duration(seconds: 60));
    return DvdHttpResponse(response.statusCode, body.takeBytes());
  } finally {
    client.close();
  }
}

/// Finds the film a title names on [Wikipedia](https://www.wikipedia.org), an
/// open service that needs no key: the film's name, year, a line about it and
/// its poster. The search sends only the words of the title.
class MovieLookupApi {
  MovieLookupApi({DvdHttp? http, Uri? endpoint})
    : _http = http ?? ioDvdHttp,
      _endpoint = endpoint ?? Uri.https("en.wikipedia.org", "/w/api.php");

  final DvdHttp _http;
  final Uri _endpoint;

  /// The films whose article matches [query], best first.
  Future<Result<List<MovieMatch>, AppError>> search(String query) =>
      guard(() async {
        final response = await _http(
          _endpoint.replace(
            queryParameters: {
              "action": "query",
              "format": "json",
              "formatversion": "2",
              "generator": "search",
              "gsrsearch": "$query film",
              "gsrnamespace": "0",
              "gsrlimit": "10",
              "prop": "description|extracts|pageimages|info",
              "exintro": "1",
              "explaintext": "1",
              "exsentences": "3",
              "exlimit": "max",
              "piprop": "thumbnail",
              "pithumbsize": "400",
              "inprop": "url",
            },
          ),
        );
        if (response.statusCode != 200) {
          throw HttpException("Wikipedia answered ${response.statusCode}");
        }
        return parse(utf8.decode(response.body));
      });

  /// The picture at [url], or null when it can't be had.
  Future<Result<Uint8List?, AppError>> picture(String url) => guard(() async {
    final response = await _http(Uri.parse(url));
    return response.statusCode == 200 ? response.body : null;
  });

  /// The films in an answer of the search.
  static List<MovieMatch> parse(String json) {
    final root = jsonDecode(json);
    final query = root is Map ? root["query"] : null;
    final pages = query is Map ? query["pages"] : null;
    if (pages is! List) return const [];
    final found = <({int index, MovieMatch match})>[];
    for (final page in pages) {
      if (page is! Map) continue;
      final description = page["description"] as String? ?? "";
      if (!_isFilm(description)) continue;
      final pageTitle = page["title"] as String? ?? "";
      final thumbnail = page["thumbnail"];
      found.add((
        index: page["index"] as int? ?? 0,
        match: MovieMatch(
          title: _stripQualifier(pageTitle),
          year: _yearOf(description) ?? _yearOf(pageTitle),
          description: description,
          summary: (page["extract"] as String?)?.trim(),
          thumbnail: thumbnail is Map ? thumbnail["source"] as String? : null,
          pageUrl: page["fullurl"] as String?,
        ),
      ));
    }
    found.sort((a, b) => a.index.compareTo(b.index));
    return [for (final entry in found) entry.match];
  }

  /// Whether a short description is of one film, not a series, a franchise or
  /// something else about films.
  static bool _isFilm(String description) =>
      RegExp(r"\bfilm\b", caseSensitive: false).hasMatch(description) &&
      !RegExp(
        r"\b(series|franchise|soundtrack|album|character|festival|studio|"
        r"company|trilogy|collection|genre|director|actor|actress)\b",
        caseSensitive: false,
      ).hasMatch(description);

  /// "Dune (2021 film)" is "Dune".
  static String _stripQualifier(String title) => title
      .replaceFirst(
        RegExp(r"\s*\((?:[^()]*\s)?film\)$", caseSensitive: false),
        "",
      )
      .trim();

  static int? _yearOf(String text) {
    final match = RegExp(r"\b(1[89]\d\d|20\d\d)\b").firstMatch(text);
    return match == null ? null : int.parse(match.group(1)!);
  }
}
