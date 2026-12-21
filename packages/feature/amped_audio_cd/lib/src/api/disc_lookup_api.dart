import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:amped_core/amped_core.dart";
import "package:amped_disc/amped_disc.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_tags/amped_tags.dart" show lookupUserAgent;

import "../classes/disc_metadata.dart";

/// What a web service answered.
class DiscHttpResponse {
  const DiscHttpResponse(this.statusCode, this.body);

  final int statusCode;
  final Uint8List body;
}

/// Gets [uri] (following redirects) with Amped's User-Agent.
typedef DiscHttp = Future<DiscHttpResponse> Function(Uri uri);

/// [DiscHttp] over `dart:io`. The User-Agent names the app and nothing about
/// the user, as MusicBrainz and the Cover Art Archive ask of a client.
Future<DiscHttpResponse> ioDiscHttp(Uri uri) async {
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
    return DiscHttpResponse(response.statusCode, body.takeBytes());
  } finally {
    client.close();
  }
}

/// Finds out what a disc is called, and what its cover looks like: the names
/// from [MusicBrainz](https://musicbrainz.org) by the disc's ID, the cover
/// from the [Cover Art Archive](https://coverartarchive.org). Both are open
/// services; MusicBrainz allows one request a second.
class DiscLookupApi {
  DiscLookupApi({
    DiscHttp? http,
    Uri? musicBrainz,
    Uri? coverArt,
    this.interval = const Duration(milliseconds: 1100),
  }) : _http = http ?? ioDiscHttp,
       _musicBrainz = musicBrainz ?? Uri.https("musicbrainz.org", "/ws/2/"),
       _coverArt = coverArt ?? Uri.https("coverartarchive.org", "/");

  final DiscHttp _http;
  final Uri _musicBrainz;
  final Uri _coverArt;

  /// How long MusicBrainz is left alone between two requests.
  final Duration interval;

  DateTime? _lastRequest;
  Future<void> _queue = Future.value();

  /// What MusicBrainz knows of the disc with [toc]: null when it does not
  /// know the disc. When several releases share the disc, the first is taken.
  Future<Result<DiscMetadata?, AppError>> lookUp(AudioToc toc) async {
    final id = toc.musicBrainzDiscId;
    final result = await guard(() async {
      final response = await _musicBrainzGet(
        _musicBrainz
            .resolve("discid/$id")
            .replace(
              queryParameters: {
                "fmt": "json",
                "inc": "recordings+artist-credits",
              },
            ),
      );
      if (response.statusCode == 404) return null;
      if (response.statusCode != 200) {
        throw HttpException("MusicBrainz answered ${response.statusCode}");
      }
      return parseDiscId(utf8.decode(response.body), id);
    });
    if (result.isFailure) {
      Arcane.log(
        "Could not look the disc up",
        level: Level.warning,
        module: "DiscLookupApi",
        metadata: {"disc": id, "error": result.error.message},
      );
    }
    return result;
  }

  /// The front cover of the MusicBrainz release [releaseId], or null when
  /// the archive has none.
  Future<Result<Uint8List?, AppError>> cover(String releaseId) async {
    final result = await guard(() async {
      final response = await _http(
        _coverArt.resolve("release/$releaseId/front-500"),
      );
      if (response.statusCode == 404) return null;
      if (response.statusCode != 200) {
        throw HttpException("The archive answered ${response.statusCode}");
      }
      return response.body;
    });
    if (result.isFailure) {
      Arcane.log(
        "Could not get the cover",
        level: Level.warning,
        module: "DiscLookupApi",
        metadata: {"release": releaseId, "error": result.error.message},
      );
    }
    return result;
  }

  /// Requests to MusicBrainz go one at a time, [interval] apart.
  Future<DiscHttpResponse> _musicBrainzGet(Uri uri) {
    final turn = _queue.then((_) async {
      final last = _lastRequest;
      if (last != null) {
        final wait = interval - DateTime.now().difference(last);
        if (wait > Duration.zero) await Future<void>.delayed(wait);
      }
      try {
        return await _http(uri);
      } finally {
        _lastRequest = DateTime.now();
      }
    });
    _queue = turn.then((_) {}, onError: (Object _) {});
    return turn;
  }

  /// The names in MusicBrainz's answer about the disc [discId], or null when
  /// it lists no release.
  static DiscMetadata? parseDiscId(String body, String discId) {
    final json = jsonDecode(body);
    if (json is! Map) return null;
    final releases = json["releases"];
    if (releases is! List || releases.isEmpty) return null;
    final release = releases.first;
    if (release is! Map) return null;
    final media = release["media"];
    Map<dynamic, dynamic>? medium;
    if (media is List) {
      for (final candidate in media) {
        if (candidate is! Map) continue;
        final discs = candidate["discs"];
        if (discs is List &&
            discs.any((disc) => disc is Map && disc["id"] == discId)) {
          medium = candidate;
          break;
        }
      }
      medium ??= media.firstWhere((m) => m is Map, orElse: () => null) as Map?;
    }
    final tracks = <DiscTrackInfo>[];
    final listed = medium?["tracks"];
    final albumArtist = _credit(release["artist-credit"]);
    if (listed is List) {
      for (final track in listed) {
        if (track is! Map) continue;
        final number = track["position"];
        if (number is! int) continue;
        final artist = _credit(track["artist-credit"]);
        tracks.add(
          DiscTrackInfo(
            number: number,
            title: _text(track["title"]),
            artist: artist == albumArtist ? null : artist,
          ),
        );
      }
    }
    final date = _text(release["date"]);
    return DiscMetadata(
      source: DiscMetadataSource.musicBrainz,
      album: _text(release["title"]),
      artist: albumArtist,
      year: date == null || date.length < 4
          ? null
          : int.tryParse(date.substring(0, 4)),
      releaseId: _text(release["id"]),
      tracks: tracks,
    );
  }

  static String? _text(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;

  /// An artist credit as it is printed: each name with the words that join
  /// it to the next.
  static String? _credit(Object? credit) {
    if (credit is! List) return null;
    final text = StringBuffer();
    for (final part in credit) {
      if (part is! Map) continue;
      text
        ..write(part["name"] ?? "")
        ..write(part["joinphrase"] ?? "");
    }
    return _text(text.toString());
  }
}
