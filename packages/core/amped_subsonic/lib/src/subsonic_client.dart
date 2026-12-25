import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:math";

import "package:amped_media_source/amped_media_source.dart";

import "package:crypto/crypto.dart";

/// The server answered, but with an error (or something that isn't the
/// Subsonic API).
class SubsonicException extends SourceException {
  const SubsonicException(super.message);

  const SubsonicException.problem(
    super.problem, {
    super.subject,
    super.status,
    super.reason,
    super.path,
  }) : super.problem();

  SubsonicException.from(super.failure) : super.from();
}

/// A client for the Subsonic API (1.16.1) that Navidrome and other servers
/// speak: https://www.navidrome.org/docs/developers/subsonic-api/
///
/// Requests are signed with the token scheme: `t=md5(password + salt)` and
/// `s=salt`, so the password itself is never sent. The salt is fixed per
/// client, which keeps the stream URLs of tracks stable between runs.
class SubsonicClient {
  SubsonicClient({
    required String server,
    required this.user,
    required String password,
    String? salt,
    HttpClient? client,
  }) : server = normalizeServer(server),
       salt = salt ?? newSalt(),
       // ignore: prefer_initializing_formals
       _password = password,
       _client = client ?? HttpClient();

  /// A random salt for [SubsonicClient.salt].
  static String newSalt() {
    final random = Random.secure();
    return [
      for (var i = 0; i < 12; i++) random.nextInt(16).toRadixString(16),
    ].join();
  }

  /// [server] without trailing slashes, and with `http://` when it names no
  /// scheme: `https://music.example.com/navidrome`.
  static String normalizeServer(String server) {
    var text = server.trim();
    while (text.endsWith("/")) {
      text = text.substring(0, text.length - 1);
    }
    if (text.isNotEmpty && !text.contains("://")) text = "http://$text";
    return text;
  }

  /// The API version this client says it speaks.
  static const apiVersion = "1.16.1";

  /// How many songs one request asks for.
  static const pageSize = 500;

  final String server;
  final String user;
  final String salt;
  final String _password;
  final HttpClient _client;

  /// The query that signs a request.
  Map<String, String> get _auth => {
    "u": user,
    "t": md5.convert(utf8.encode("$_password$salt")).toString(),
    "s": salt,
    "v": apiVersion,
    "c": "amped",
    "f": "json",
  };

  Uri _uri(String method, [Map<String, String> parameters = const {}]) {
    final base = Uri.parse("$server/rest/$method");
    return base.replace(queryParameters: {..._auth, ...parameters});
  }

  Future<Map<String, dynamic>> _get(
    String method, [
    Map<String, String> parameters = const {},
  ]) async {
    final Map<String, dynamic> body;
    try {
      final request = await _client
          .getUrl(_uri(method, parameters))
          .timeout(const Duration(seconds: 20));
      final response = await request.close().timeout(
        const Duration(seconds: 60),
      );
      if (response.statusCode == 401 || response.statusCode == 403) {
        final said = await readServerMessage(response);
        throw said == null
            ? const RemoteAuthException.problem(SourceProblem.signInRefused)
            : RemoteAuthException(said);
      }
      if (response.statusCode != 200) {
        throw SubsonicException.from(await failureOf(response));
      }
      final text = await answerText(response);
      final decoded = await decodeJson(text);
      if (decoded is! Map<String, dynamic> ||
          decoded["subsonic-response"] is! Map<String, dynamic>) {
        throw const SubsonicException.problem(
          SourceProblem.notAServer,
          subject: "Subsonic",
        );
      }
      body = decoded["subsonic-response"] as Map<String, dynamic>;
    } on FormatException {
      throw const SubsonicException.problem(
        SourceProblem.notAServer,
        subject: "Subsonic",
      );
    } on SocketException catch (error) {
      throw SubsonicException(error.message);
    } on TimeoutException {
      throw const SubsonicException.problem(SourceProblem.noAnswer);
    } on HandshakeException catch (error) {
      throw SubsonicException(error.message);
    }
    if (body["status"] != "ok") {
      final error = body["error"];
      final code = error is Map ? error["code"] : null;
      final said = error is Map ? error["message"] : null;
      // 40: wrong name or password; 41: token auth not supported.
      final auth = code == 40 || code == 41 || code == 44;
      if (said != null) {
        throw auth ? RemoteAuthException("$said") : SubsonicException("$said");
      }
      const problem = SourceProblem.reportedError;
      final subject = error is Map ? "$code" : null;
      throw auth
          ? RemoteAuthException.problem(problem, subject: subject)
          : SubsonicException.problem(problem, subject: subject);
    }
    return body;
  }

  /// Throws when the server can't be reached or the sign-in is refused.
  Future<void> ping() => _get("ping");

  /// Rates the song [id] with [stars] (1 to 5); 0 removes the rating.
  Future<void> setRating(String id, int stars) =>
      _get("setRating", {"id": id, "rating": "$stars"});

  /// Whether the server has the song [id] for this user. Throws when it says
  /// anything but the song, which may also be how it says no.
  Future<bool> hasSong(String id) async {
    final song = (await _get("getSong", {"id": id}))["song"];
    if (song is! Map<String, dynamic>) throw _notUnderstood;
    return song["id"] == id;
  }

  /// The user's bookmarks, one per song at most. Throws when the answer, or
  /// any bookmark in it, is not understood: a bookmark that went missing here
  /// would look removed.
  ///
  /// Not verified against a server; taken from the API's documentation and
  /// Navidrome's source: positions are in milliseconds, a position of 0 is
  /// left out, and a user without bookmarks gets a `bookmarks` object without
  /// a `bookmark` list.
  Future<List<ServerBookmark>> bookmarks() async {
    final body = await _get("getBookmarks");
    final holder = body["bookmarks"];
    if (holder is! Map<String, dynamic>) throw _notUnderstood;
    if (!holder.containsKey("bookmark")) return const [];
    final list = holder["bookmark"];
    if (list is! List) throw _notUnderstood;
    return [for (final bookmark in list) _bookmark(bookmark)];
  }

  static const _notUnderstood = SubsonicException.problem(
    SourceProblem.notAServer,
    subject: "Subsonic",
  );

  static ServerBookmark _bookmark(Object? bookmark) {
    if (bookmark is! Map<String, dynamic>) throw _notUnderstood;
    final entry = bookmark["entry"];
    final id = entry is Map ? entry["id"] : null;
    final position = bookmark.containsKey("position")
        ? bookmark["position"]
        : 0;
    if (id is! String || id.isEmpty || position is! int || position < 0) {
      throw _notUnderstood;
    }
    final title = (entry as Map)["title"];
    final comment = bookmark["comment"];
    return ServerBookmark(
      key: _bookmarkKey(id, position),
      itemId: id,
      position: Duration(milliseconds: position),
      title: title is String ? title : "",
      note: comment is String ? comment : "",
    );
  }

  static String _bookmarkKey(String id, int milliseconds) =>
      "$id@$milliseconds";

  /// Bookmarks [position] of the song [id] with the [comment], in place of the
  /// bookmark it has. Returns the bookmark's key.
  Future<String> putBookmark(
    String id,
    Duration position,
    String comment,
  ) async {
    final milliseconds = position.inMilliseconds;
    await _get("createBookmark", {
      "id": id,
      "position": "$milliseconds",
      "comment": comment,
    });
    return _bookmarkKey(id, milliseconds);
  }

  /// Removes the bookmark [key]. The server removes by song, whatever the
  /// position, so it is asked first whether the bookmark is still that one.
  Future<void> deleteBookmark(String key) async {
    for (final bookmark in await bookmarks()) {
      if (bookmark.key == key) {
        await _get("deleteBookmark", {"id": bookmark.itemId});
      }
    }
  }

  /// Where [id]'s audio is streamed from, as it came (no transcoding).
  String streamUrl(String id) => _uri("stream", {
    "id": id,
    "format": "raw",
  }).toString();

  /// Where the cover of the song [id] is, scaled to [size] pixels.
  String coverArtUrl(String id, {int size = 600}) => _uri("getCoverArt", {
    "id": id,
    "size": "$size",
  }).toString();

  /// Every song on the server, a page at a time: [onPage] gets each page's
  /// tracks as they arrive. Their paths are [pathOf] of the song's id (the
  /// stream URL when null). Stops after the page it is on when [isCancelled]
  /// says so.
  Future<void> songs({
    required void Function(List<TrackTags> page) onPage,
    String Function(String id)? pathOf,
    bool Function()? isCancelled,
  }) async {
    for (var offset = 0; ; offset += pageSize) {
      if (isCancelled?.call() ?? false) return;
      // An empty query matches everything (Navidrome and OpenSubsonic).
      final body = await _get("search3", {
        "query": "",
        "artistCount": "0",
        "albumCount": "0",
        "songCount": "$pageSize",
        "songOffset": "$offset",
      });
      final result = body["searchResult3"];
      final songs = result is Map && result["song"] is List
          ? (result["song"] as List).whereType<Map<String, dynamic>>().toList()
          : const <Map<String, dynamic>>[];
      if (songs.isNotEmpty)
        onPage([for (final song in songs) _track(song, pathOf ?? streamUrl)]);
      if (songs.length < pageSize) return;
    }
  }

  TrackTags _track(
    Map<String, dynamic> song,
    String Function(String id) pathOf,
  ) {
    int? number(String key) => switch (song[key]) {
      final int value => value,
      final num value => value.toInt(),
      final String value => int.tryParse(value),
      _ => null,
    };
    final id = "${song["id"]}";
    final seconds = number("duration");
    final genre = song["genre"];
    return TrackTags(
      pathOf(id),
      artist: song["artist"] as String?,
      album: song["album"] as String?,
      title: song["title"] as String?,
      trackNumber: number("track"),
      discNumber: number("discNumber"),
      year: number("year"),
      duration: seconds == null ? null : Duration(seconds: seconds),
      bitrate: number("bitRate"),
      sampleRate: number("samplingRate"),
      channels: number("channelCount"),
      genres: [if (genre is String && genre.isNotEmpty) genre],
      rating: ratingStars(number("userRating")),
    );
  }

  void close() => _client.close(force: true);
}
