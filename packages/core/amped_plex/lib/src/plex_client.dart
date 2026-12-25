import "dart:async";
import "dart:io";

import "package:amped_media_source/amped_media_source.dart";

/// The server answered, but with an error (or something that isn't Plex).
class PlexException extends SourceException {
  const PlexException(super.message);

  const PlexException.problem(
    super.problem, {
    super.subject,
    super.status,
    super.reason,
    super.path,
  }) : super.problem();

  PlexException.from(super.failure) : super.from();
}

/// A client for a Plex Media Server's music libraries, signed in with an
/// `X-Plex-Token`: https://support.plex.tv/articles/204059436/
class PlexClient {
  PlexClient({
    required String server,
    required String token,
    HttpClient? client,
  }) : server = normalizeServer(server),
       // ignore: prefer_initializing_formals
       _token = token,
       _client = client ?? HttpClient();

  /// [server] without trailing slashes, and with `http://` when it names no
  /// scheme: `http://nas:32400`.
  static String normalizeServer(String server) {
    var text = server.trim();
    while (text.endsWith("/")) {
      text = text.substring(0, text.length - 1);
    }
    if (text.isNotEmpty && !text.contains("://")) text = "http://$text";
    return text;
  }

  /// How many tracks one request asks for.
  static const pageSize = 500;

  /// The type of a track in Plex's `type=` filter.
  static const _trackType = 10;

  final String server;
  final String _token;
  final HttpClient _client;

  Uri _uri(String path, [Map<String, String> parameters = const {}]) {
    final base = Uri.parse("$server$path");
    return base.replace(
      queryParameters: {
        ...base.queryParameters,
        ...parameters,
        "X-Plex-Token": _token,
      },
    );
  }

  /// Sends a request and returns the body of the answer.
  Future<String> _send(
    String method,
    String path, [
    Map<String, String> parameters = const {},
  ]) async {
    try {
      final request = await _client
          .openUrl(method, _uri(path, parameters))
          .timeout(const Duration(seconds: 20));
      request.headers
        ..set("Accept", "application/json")
        ..set("X-Plex-Client-Identifier", "amped")
        ..set("X-Plex-Product", "Amped");
      final response = await request.close().timeout(
        const Duration(seconds: 60),
      );
      if (response.statusCode == 401 || response.statusCode == 403) {
        final said = await readServerMessage(response);
        throw said == null
            ? const RemoteAuthException.problem(SourceProblem.tokenRefused)
            : RemoteAuthException(said);
      }
      if (response.statusCode != 200) {
        throw PlexException.from(await failureOf(response, path: path));
      }
      return await answerText(response);
    } on FormatException {
      throw const PlexException.problem(
        SourceProblem.notAServer,
        subject: "Plex",
      );
    } on SocketException catch (error) {
      throw PlexException(error.message);
    } on TimeoutException {
      throw const PlexException.problem(SourceProblem.noAnswer);
    } on HandshakeException catch (error) {
      throw PlexException(error.message);
    }
  }

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, String> parameters = const {},
  ]) async {
    final text = await _send("GET", path, parameters);
    try {
      final decoded = await decodeJson(text);
      if (decoded is! Map<String, dynamic> ||
          decoded["MediaContainer"] is! Map<String, dynamic>) {
        throw const PlexException.problem(
          SourceProblem.notAServer,
          subject: "Plex",
        );
      }
      return decoded["MediaContainer"] as Map<String, dynamic>;
    } on FormatException {
      throw const PlexException.problem(
        SourceProblem.notAServer,
        subject: "Plex",
      );
    }
  }

  /// Rates the item [ratingKey] with [stars] (1 to 5; Plex counts to 10);
  /// 0 removes the rating.
  Future<void> setRating(String ratingKey, int stars) =>
      _send("PUT", "/:/rate", {
        "identifier": "com.plexapp.plugins.library",
        "key": ratingKey,
        // -1 takes the rating away.
        "rating": "${stars <= 0 ? -1 : stars * 2}",
      });

  /// The part keys of at most [limit] tracks that sound like the track
  /// [ratingKey], the closest first. Needs the server's sonic analysis; an
  /// unanalyzed library has none to give.
  Future<List<String>> similarTracks(String ratingKey, {int limit = 50}) async {
    final body = await _get("/library/metadata/$ratingKey/nearest", {
      "limit": "$limit",
      "maxDistance": "0.25",
    });
    return [
      for (final item in _list(body["Metadata"]))
        if (_track(item, (key) => key)?.path case final key?) key,
    ];
  }

  static List<Map<String, dynamic>> _list(Object? value) => value is List
      ? value.whereType<Map<String, dynamic>>().toList()
      : const [];

  /// Throws when the server can't be reached or the token is refused.
  Future<void> ping() => _get("/library/sections");

  /// The keys of the music libraries (those of type "artist").
  Future<List<String>> musicSections() async {
    final body = await _get("/library/sections");
    return [
      for (final section in _list(body["Directory"]))
        if (section["type"] == "artist") "${section["key"]}",
    ];
  }

  /// Where the file [partKey] (`/library/parts/...`) is streamed from.
  String streamUrl(String partKey) => _uri(partKey).toString();

  /// Every track of every music library, a page at a time: [onPage] gets
  /// each page's tracks as they arrive. Their paths are [pathOf] of the
  /// track's part key. Stops after the page it is on when [isCancelled]
  /// says so.
  Future<void> tracks({
    required void Function(List<TrackTags> page) onPage,
    String Function(String partKey)? pathOf,
    bool Function()? isCancelled,
  }) async {
    for (final section in await musicSections()) {
      for (var offset = 0; ; offset += pageSize) {
        if (isCancelled?.call() ?? false) return;
        final body = await _get("/library/sections/$section/all", {
          "type": "$_trackType",
          "X-Plex-Container-Start": "$offset",
          "X-Plex-Container-Size": "$pageSize",
        });
        final items = _list(body["Metadata"]);
        final page = [
          for (final item in items) ?_track(item, pathOf ?? streamUrl),
        ];
        if (page.isNotEmpty) onPage(page);
        if (items.length < pageSize) break;
      }
    }
  }

  /// The keys of the libraries of the given Plex section [types]
  /// (`movie`, `show`).
  Future<List<({String key, String type})>> videoSections() async {
    final body = await _get("/library/sections");
    return [
      for (final section in _list(body["Directory"]))
        if (section["type"] == "movie" || section["type"] == "show")
          (key: "${section["key"]}", type: "${section["type"]}"),
    ];
  }

  /// Every movie and episode of the video libraries, a page at a time like
  /// [tracks]. Titles are the movie's, or "Show - S01E02 - Episode".
  Future<void> videos({
    required void Function(List<TrackTags> page) onPage,
    String Function(String partKey)? pathOf,
    bool Function()? isCancelled,
  }) async {
    for (final section in await videoSections()) {
      // 1 is a movie, 4 an episode.
      final type = section.type == "movie" ? 1 : 4;
      final summaries = section.type == "show"
          ? await _showSummaries(section.key)
          : const <String, String>{};
      for (var offset = 0; ; offset += pageSize) {
        if (isCancelled?.call() ?? false) return;
        final body = await _get("/library/sections/${section.key}/all", {
          "type": "$type",
          "X-Plex-Container-Start": "$offset",
          "X-Plex-Container-Size": "$pageSize",
        });
        final items = _list(body["Metadata"]);
        final page = [
          for (final item in items)
            ?_video(item, pathOf ?? streamUrl, summaries),
        ];
        if (page.isNotEmpty) onPage(page);
        if (items.length < pageSize) break;
      }
    }
  }

  /// What each show of the library [section] is about, by its key.
  Future<Map<String, String>> _showSummaries(String section) async {
    final summaries = <String, String>{};
    for (var offset = 0; ; offset += pageSize) {
      final body = await _get("/library/sections/$section/all", {
        "type": "2",
        "X-Plex-Container-Start": "$offset",
        "X-Plex-Container-Size": "$pageSize",
      });
      final items = _list(body["Metadata"]);
      for (final item in items) {
        final summary = item["summary"];
        if (summary is String && summary.isNotEmpty) {
          summaries["${item["ratingKey"]}"] = summary;
        }
      }
      if (items.length < pageSize) break;
    }
    return summaries;
  }

  TrackTags? _video(
    Map<String, dynamic> item,
    String Function(String partKey) pathOf,
    Map<String, String> summaries,
  ) {
    final track = _track(item, pathOf);
    if (track == null) return null;
    final show = item["grandparentTitle"] as String?;
    return TrackTags(
      track.path,
      artist: show,
      album: show == null ? null : item["parentTitle"] as String?,
      title: item["title"] as String?,
      trackNumber: track.trackNumber,
      discNumber: track.discNumber,
      year: track.year,
      duration: track.duration,
      bitrate: track.bitrate,
      channels: track.channels,
      genres: track.genres,
      imageUrl: _url(item["thumb"]) ?? track.imageUrl,
      published: _date(item["originallyAvailableAt"]),
      progress: _watched(item, track.duration),
      description: _text(item["summary"]),
      showDescription: summaries["${item["grandparentRatingKey"]}"],
      showImageUrl: show == null ? null : _url(item["grandparentThumb"]),
      seasonImageUrl: show == null ? null : _url(item["parentThumb"]),
      added: _epoch(item["addedAt"]),
      lastWatched: _epoch(item["lastViewedAt"]),
      rating: track.rating,
      ratingId: track.ratingId,
    );
  }

  String? _url(Object? path) =>
      path is String && path.isNotEmpty ? _uri(path).toString() : null;

  static String? _text(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;

  /// A date written `2023-01-03`.
  static DateTime? _date(Object? value) =>
      value is String ? DateTime.tryParse(value) : null;

  /// A moment given in seconds since 1970.
  static DateTime? _epoch(Object? value) => value is num && value > 0
      ? DateTime.fromMillisecondsSinceEpoch(value.toInt() * 1000, isUtc: true)
      : null;

  /// How much was watched, 0 to 1 (1 when finished); null when not started.
  static double? _watched(Map<String, dynamic> item, Duration? length) {
    final offset = item["viewOffset"];
    if (offset is num &&
        offset > 0 &&
        length != null &&
        length > Duration.zero) {
      return (offset / length.inMilliseconds).clamp(0.0, 1.0).toDouble();
    }
    final count = item["viewCount"];
    return count is num && count > 0 ? 1.0 : null;
  }

  /// The music playlists of the server. A smart one that no track matches now
  /// is left out.
  Future<List<ServerPlaylist>> musicPlaylists() async {
    final body = await _get("/playlists", {"playlistType": "audio"});
    final playlists = <ServerPlaylist>[];
    for (final playlist in _list(body["Metadata"])) {
      final key = playlist["ratingKey"];
      final title = playlist["title"];
      if (key == null || title is! String) continue;
      final smart = playlist["smart"] == true;
      if (smart && !await _hasItems("$key")) continue;
      playlists.add((id: "$key", name: title, smart: smart));
    }
    return playlists;
  }

  /// Whether the playlist [ratingKey] has a track; true when that can't be
  /// told, so that opening it says why. Plex's own `leafCount` of a smart
  /// playlist can be out of date, so one item is asked for.
  Future<bool> _hasItems(String ratingKey) async {
    try {
      final body = await _get("/playlists/$ratingKey/items", {
        "X-Plex-Container-Start": "0",
        "X-Plex-Container-Size": "1",
      });
      return _list(body["Metadata"]).isNotEmpty;
    } on PlexException {
      return true;
    }
  }

  /// The tracks of the playlist [ratingKey], in its order. Their paths are
  /// [pathOf] of their part keys.
  Future<List<TrackTags>> playlistTracks(
    String ratingKey, {
    String Function(String partKey)? pathOf,
  }) async {
    final body = await _get("/playlists/$ratingKey/items");
    return [
      for (final item in _list(body["Metadata"]))
        ?_track(item, pathOf ?? streamUrl),
    ];
  }

  /// How many tracks one request adds to a playlist, to keep its address
  /// short.
  static const _addedAtOnce = 200;

  /// Puts the tracks [ratingKeys] at the end of the playlist [ratingKey].
  Future<void> addToPlaylist(String ratingKey, List<String> ratingKeys) async {
    final machine = (await _get("/identity"))["machineIdentifier"];
    if (machine is! String) {
      throw const PlexException.problem(
        SourceProblem.notAServer,
        subject: "Plex",
      );
    }
    for (var from = 0; from < ratingKeys.length; from += _addedAtOnce) {
      final keys = ratingKeys.skip(from).take(_addedAtOnce).join(",");
      await _send("PUT", "/playlists/$ratingKey/items", {
        "uri":
            "server://$machine/com.plexapp.plugins.library/library/metadata/"
            "$keys",
      });
    }
  }

  /// The video playlists of the server, each with the paths of its items
  /// ([pathOf] of their part keys), by name.
  Future<Map<String, List<String>>> videoPlaylists({
    String Function(String partKey)? pathOf,
  }) async {
    final lists = <String, List<String>>{};
    final body = await _get("/playlists", {"playlistType": "video"});
    for (final playlist in _list(body["Metadata"])) {
      final key = playlist["ratingKey"];
      final title = playlist["title"];
      if (key == null || title is! String) continue;
      final items = await _get("/playlists/$key/items");
      final paths = <String>[];
      for (final item in _list(items["Metadata"])) {
        final track = _track(item, pathOf ?? streamUrl);
        if (track != null) paths.add(track.path);
      }
      lists[title] = paths;
    }
    return lists;
  }

  /// The track of [item], or null when it has no file.
  TrackTags? _track(
    Map<String, dynamic> item,
    String Function(String partKey) pathOf,
  ) {
    int? number(Object? value) => switch (value) {
      final int value => value,
      final num value => value.toInt(),
      final String value => int.tryParse(value),
      _ => null,
    };
    final media = _list(item["Media"]);
    final first = media.isEmpty ? null : media.first;
    final parts = first == null
        ? const <Map<String, dynamic>>[]
        : _list(first["Part"]);
    final key = parts.isEmpty ? null : parts.first["key"];
    if (key is! String) return null;
    final milliseconds = number(item["duration"]) ?? number(first?["duration"]);
    final artist =
        (item["originalTitle"] ?? item["grandparentTitle"]) as String?;
    return TrackTags(
      pathOf(key),
      artist: artist,
      album: item["parentTitle"] as String?,
      title:
          _text(item["title"]) ??
          _fileName(parts.first["file"], artist: artist),
      trackNumber: number(item["index"]),
      discNumber: number(item["parentIndex"]),
      year: number(item["parentYear"] ?? item["year"]),
      duration: milliseconds == null
          ? null
          : Duration(milliseconds: milliseconds),
      bitrate: number(first?["bitrate"]),
      channels: number(first?["audioChannels"]),
      genres: [
        for (final genre in _list(item["Genre"]))
          if (genre["tag"] is String) genre["tag"] as String,
      ],
      imageUrl: _thumbUrl(item),
      artistImageUrl: _url(item["grandparentThumb"]),
      rating: ratingStars(item["userRating"], outOf: 10),
      ratingId: item["ratingKey"]?.toString(),
    );
  }

  /// What the file at [path] on the server is called, without its extension:
  /// the name of a track that has no title. A leading "[artist] - " is left
  /// off, as the artist is shown beside the title.
  static String? _fileName(Object? path, {String? artist}) {
    if (path is! String) return null;
    final name = path.split(RegExp(r"[/\\]")).last;
    final dot = name.lastIndexOf(".");
    var title = dot > 0 ? name.substring(0, dot) : name;
    final prefix = "$artist - ";
    if (title.toLowerCase().startsWith(prefix.toLowerCase())) {
      title = title.substring(prefix.length);
    }
    return _text(title);
  }

  /// Where the picture of [item] is: its own, else its album's or show's.
  String? _thumbUrl(Map<String, dynamic> item) {
    for (final key in const ["thumb", "parentThumb", "grandparentThumb"]) {
      final thumb = item[key];
      if (thumb is String && thumb.isNotEmpty) return _uri(thumb).toString();
    }
    return null;
  }

  void close() => _client.close(force: true);
}
