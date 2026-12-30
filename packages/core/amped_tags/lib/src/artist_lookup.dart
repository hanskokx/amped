import "dart:convert";
import "dart:io";

import "package:amped_core/amped_core.dart";

import "musicbrainz_gate.dart";
import "tag_lookup.dart";

/// [name] as two spellings of one artist's name compare: without case, extra
/// spaces (none around a separator) or the style of an apostrophe, and with
/// `and` as `&`.
String foldArtistName(String name) => name
    .toLowerCase()
    .replaceAll(RegExp("[’‘]"), "'")
    .replaceAll(RegExp(r"\s+"), " ")
    .replaceAll(" and ", " & ")
    .replaceAllMapped(RegExp(r" ?([&+,/;•]) ?"), (m) => m[1]!)
    .trim();

/// The MusicBrainz search for the artists called [name].
Uri musicBrainzArtistUri(String name) {
  final spellings = {
    name,
    name.replaceAll(" & ", " and "),
    name.replaceAll(RegExp(" and ", caseSensitive: false), " & "),
  };
  final query = [
    for (final spelling in spellings)
      for (final field in const ["artist", "alias"])
        '$field:"${spelling.replaceAllMapped(RegExp(r'["\\]'), (m) => "\\${m[0]}")}"',
  ].join(" OR ");
  return Uri.https("musicbrainz.org", "/ws/2/artist", {
    "query": query,
    "fmt": "json",
    "limit": "10",
  });
}

/// Whether the search answer [body] has an artist whose name or alias is
/// [name]. A high score alone is not a match.
bool matchesArtist(String body, String name) {
  final json = jsonDecode(body);
  if (json case {"artists": final List<Object?> artists}) {
    final wanted = foldArtistName(name);
    bool named(Object? entry) => switch (entry) {
      {"name": final String found} => foldArtistName(found) == wanted,
      _ => false,
    };
    return artists.any(
      (artist) =>
          named(artist) ||
          switch (artist) {
            {"aliases": final List<Object?> aliases} => aliases.any(named),
            _ => false,
          },
    );
  }
  throw const FormatException("No artists in the answer");
}

/// Asks MusicBrainz whether a name is one artist's, behind the requests the
/// user is waiting for.
class ArtistLookup {
  ArtistLookup({
    required this._gate,
    this._http = ioLookupHttp,
    Future<void> Function(Duration)? wait,
  }) : _wait = wait ?? Future<void>.delayed;

  final LookupHttp _http;
  final MusicBrainzGate _gate;
  final Future<void> Function(Duration) _wait;

  /// Whether [name] is an artist MusicBrainz knows. A failure says nothing of
  /// the name, which is kept out of the log.
  Future<Result<bool, AppError>> call(String name) => Guard.run(
    () async {
      final uri = musicBrainzArtistUri(name);
      var response = await _get(uri);
      // 503 is MusicBrainz's "slow down"; try once more.
      if (response.statusCode == 503) {
        await _wait(const Duration(seconds: 2));
        response = await _get(uri);
      }
      if (response.statusCode != 200) {
        throw HttpException("MusicBrainz answered ${response.statusCode}");
      }
      try {
        return matchesArtist(response.body, name);
      } on FormatException {
        throw const HttpException("MusicBrainz's answer could not be read");
      }
    },
    module: "ArtistLookup",
    method: "call",
  );

  // An exception from the request names its address, which holds the name.
  Future<LookupResponse> _get(Uri uri) => _gate.run(
    () => _http(uri).onError<Exception>(
      (error, _) => throw HttpException(
        "MusicBrainz could not be reached (${error.runtimeType})",
      ),
    ),
    background: true,
  );
}
