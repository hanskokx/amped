import "dart:async";
import "dart:convert";
import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:xml/xml.dart";

import "../classes/radio_station.dart";

/// The Shoutcast directory's own API, which answers only to a developer key.
/// Every call returns a `Result`: a key the directory refuses is an
/// `AuthError`, a directory that can't be reached a `NetworkError`.
class ShoutcastApi {
  ShoutcastApi({
    Uri? base,
    HttpClient Function()? client,
    this.timeout = const Duration(seconds: 15),
    this.limit = 50,
  }) : _base = base ?? Uri.parse("https://api.shoutcast.com"),
       _client = client ?? HttpClient.new;

  final Uri _base;
  final HttpClient Function() _client;

  /// How long a call may take.
  final Duration timeout;

  /// How many stations a list holds at most.
  final int limit;

  static const _maxBytes = 4 << 20;

  /// The genres, by name.
  Future<Result<List<String>, AppError>> genres(String key) => _call(
    "genrelist",
    key,
    {},
    (doc) => [
      for (final genre in doc.findAllElements("genre"))
        if ((genre.getAttribute("name") ?? "").isNotEmpty)
          genre.getAttribute("name")!,
    ],
  );

  /// The most listened-to stations.
  Future<Result<List<RadioStation>, AppError>> top(String key) =>
      _call("Top500", key, {"limit": "$limit"}, _stations);

  /// The stations of [genre].
  Future<Result<List<RadioStation>, AppError>> byGenre(
    String key,
    String genre,
  ) => _call(
    "genresearch",
    key,
    {"genre": genre, "limit": "$limit"},
    _stations,
  );

  /// The stations whose name, genre or track matches [query].
  Future<Result<List<RadioStation>, AppError>> search(
    String key,
    String query,
  ) => _call(
    "stationsearch",
    key,
    {"search": query, "limit": "$limit"},
    _stations,
  );

  static List<RadioStation> _stations(XmlDocument doc) => [
    for (final element in doc.findAllElements("station"))
      if (int.tryParse(element.getAttribute("id") ?? "") case final id?)
        RadioStation(
          id: "shoutcast:$id",
          streamUrl:
              "${Uri.https("yp.shoutcast.com", "/sbin/tunein-station.pls", {"id": "$id"})}",
          name: element.getAttribute("name") ?? "",
          genre: element.getAttribute("genre") ?? "",
          codec: RadioStation.codecOf(element.getAttribute("mt") ?? ""),
          bitrate: int.tryParse(element.getAttribute("br") ?? "") ?? 0,
          listeners: int.tryParse(element.getAttribute("lc") ?? "") ?? 0,
          logo: _logo(element.getAttribute("logo")),
          nowPlaying: element.getAttribute("ct") ?? "",
        ),
  ];

  static String? _logo(String? logo) {
    final uri = Uri.tryParse(logo ?? "");
    return uri != null && uri.hasScheme && uri.host.isNotEmpty ? logo : null;
  }

  Future<Result<T, AppError>> _call<T>(
    String call,
    String key,
    Map<String, String> query,
    T Function(XmlDocument doc) parse,
  ) async {
    final result = await guard(
      () async => parse(await _fetch(call, key, query)),
      map: (exception) => exception is _Refused
          ? AuthError("The directory refused the key", cause: exception)
          : null,
    );
    if (result.isFailure) {
      Arcane.log(
        "Could not read the Shoutcast directory",
        level: Level.warning,
        module: "ShoutcastApi",
        metadata: {"call": call, "error": result.error.message},
      );
    }
    return result;
  }

  Future<XmlDocument> _fetch(
    String call,
    String key,
    Map<String, String> query,
  ) async {
    final client = _client()..userAgent = "amped";
    try {
      final url = _base.replace(
        path: "/legacy/$call",
        queryParameters: {"k": key, ...query},
      );
      final request = await client.getUrl(url).timeout(timeout);
      final response = await request.close().timeout(timeout);
      if (response.statusCode == HttpStatus.unauthorized ||
          response.statusCode == HttpStatus.forbidden) {
        unawaited(response.drain<void>().catchError((_) {}));
        throw const _Refused();
      }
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
      final doc = XmlDocument.parse(utf8.decode(bytes, allowMalformed: true));
      final status = int.tryParse(
        doc.findAllElements("statusCode").firstOrNull?.innerText ?? "",
      );
      if (status == 401 || status == 403) throw const _Refused();
      if (status != null && status != 200) {
        throw HttpException("The directory answered $status");
      }
      return doc;
    } finally {
      client.close(force: true);
    }
  }
}

/// The directory said the key is not one it knows.
class _Refused implements Exception {
  const _Refused();
}
