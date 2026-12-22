import "dart:async";
import "dart:convert";
import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";

import "../classes/radio_station.dart";

/// The Radio Browser community directory (radio-browser.info): open data and
/// an open API that needs no key. Every call returns a `Result`.
class RadioBrowserApi {
  RadioBrowserApi({
    Uri? base,
    HttpClient Function()? client,
    this.timeout = const Duration(seconds: 15),
    this.limit = 50,
  }) : _base = base ?? Uri.parse("https://all.api.radio-browser.info"),
       _client = client ?? HttpClient.new;

  final Uri _base;
  final HttpClient Function() _client;

  /// How long a call may take.
  final Duration timeout;

  /// How many stations a list holds at most.
  final int limit;

  static const _maxBytes = 8 << 20;

  /// The genres (the directory's tags) with the most stations.
  Future<Result<List<String>, AppError>> genres() => _call(
    "/json/tags",
    {
      "order": "stationcount",
      "reverse": "true",
      "limit": "60",
      "hidebroken": "true",
    },
    (json) => [
      for (final tag in json)
        if (tag is Map &&
            tag["name"] is String &&
            _plain(tag["name"] as String))
          tag["name"] as String,
    ],
  );

  /// The stations most often played.
  Future<Result<List<RadioStation>, AppError>> top() =>
      _stations({"order": "clickcount"});

  /// The stations tagged [genre].
  Future<Result<List<RadioStation>, AppError>> byGenre(String genre) =>
      _stations({"tag": genre, "tagExact": "true", "order": "clickcount"});

  /// The stations whose name matches [query].
  Future<Result<List<RadioStation>, AppError>> search(String query) =>
      _stations({"name": query, "order": "clickcount"});

  /// The station(s) the directory knows at the stream address [url], so a
  /// stream in the playlist can be named. Unlike the lists this asks no
  /// ordering and keeps offline stations, whose name still resolves.
  Future<Result<List<RadioStation>, AppError>> byUrl(String url) =>
      _call("/json/stations/byurl", {"url": url}, _stationList);

  /// Whether a tag is worth listing: a word, not a stray symbol or a string
  /// of digits.
  static bool _plain(String tag) =>
      tag.trim().length > 1 && RegExp("[A-Za-z]").hasMatch(tag);

  Future<Result<List<RadioStation>, AppError>> _stations(
    Map<String, String> query,
  ) => _call(
    "/json/stations/search",
    {"reverse": "true", "hidebroken": "true", "limit": "$limit", ...query},
    _stationList,
  );

  static List<RadioStation> _stationList(List<Object?> json) => [
    for (final item in json)
      if (_station(item) case final station?) station,
  ];

  static RadioStation? _station(Object? item) {
    if (item is! Map) return null;
    final id = item["stationuuid"];
    final name = item["name"];
    if (id is! String || name is! String || item["hls"] == 1) return null;
    final resolved = item["url_resolved"];
    final url = resolved is String && resolved.isNotEmpty
        ? resolved
        : item["url"];
    if (url is! String || !url.startsWith("http")) return null;
    final favicon = Uri.tryParse("${item["favicon"] ?? ""}");
    final tags = "${item["tags"] ?? ""}"
        .split(",")
        .map((tag) => tag.trim())
        .where((tag) => tag.isNotEmpty)
        .take(2);
    return RadioStation(
      id: "radiobrowser:$id",
      name: name.trim(),
      streamUrl: url,
      genre: tags.join(", "),
      codec: "${item["codec"] ?? ""}".toUpperCase(),
      bitrate: item["bitrate"] is int ? item["bitrate"] as int : 0,
      logo: favicon != null && favicon.hasScheme && favicon.host.isNotEmpty
          ? "$favicon"
          : null,
    );
  }

  Future<Result<T, AppError>> _call<T>(
    String path,
    Map<String, String> query,
    T Function(List<Object?> json) parse,
  ) async {
    final result = await guard(() async => parse(await _fetch(path, query)));
    if (result.isFailure) {
      Arcane.log(
        "Could not read the Radio Browser directory",
        level: Level.warning,
        module: "RadioBrowserApi",
        metadata: {"call": path, "error": result.error.message},
      );
    }
    return result;
  }

  Future<List<Object?>> _fetch(String path, Map<String, String> query) async {
    final client = _client()..userAgent = "amped";
    try {
      final request = await client
          .getUrl(_base.replace(path: path, queryParameters: query))
          .timeout(timeout);
      final response = await request.close().timeout(timeout);
      if (response.statusCode != HttpStatus.ok) {
        unawaited(response.drain<void>().catchError((_) {}));
        throw HttpException("The directory answered ${response.statusCode}");
      }
      final bytes = <int>[];
      await for (final chunk in response.timeout(timeout)) {
        bytes.addAll(chunk);
        if (bytes.length > _maxBytes) {
          throw const HttpException("The directory's answer is too long");
        }
      }
      final json = jsonDecode(utf8.decode(bytes, allowMalformed: true));
      if (json is! List) {
        throw const FormatException("The directory's answer is not a list");
      }
      return json;
    } finally {
      client.close(force: true);
    }
  }
}
