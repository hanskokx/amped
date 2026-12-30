import "dart:convert";
import "dart:io";

import "package:amped_tags/amped_tags.dart";
import "package:flutter_test/flutter_test.dart";

String answer(String name, {List<String> aliases = const []}) => jsonEncode({
  "artists": [
    {
      "score": 100,
      "name": name,
      "aliases": [
        for (final alias in aliases) {"name": alias},
      ],
    },
  ],
});

void main() {
  MusicBrainzGate gate() => MusicBrainzGate(interval: Duration.zero);

  test("a name or an alias equal to the one asked for is a match", () {
    expect(matchesArtist(answer("AC/DC"), "ac/dc"), isTrue);
    expect(
      matchesArtist(answer("X", aliases: ["AC/DC"]), "AC/DC"),
      isTrue,
    );
    expect(
      matchesArtist(answer("Above & Beyond"), "Above and Beyond"),
      isTrue,
    );
    expect(matchesArtist(answer("Above"), "Above & Beyond"), isFalse);
  });

  test("spacing around a separator does not matter", () {
    expect(matchesArtist(answer("AC/DC"), "AC / DC"), isTrue);
    expect(
      matchesArtist(answer("Simon & Garfunkel"), "Simon&Garfunkel"),
      isTrue,
    );
  });

  test("the query escapes quotes and backslashes", () {
    final query = musicBrainzArtistUri(r'A "B" \ C').queryParameters["query"]!;
    expect(query, contains(r'artist:"A \"B\" \\ C"'));
    expect(query, contains(r'alias:"A \"B\" \\ C"'));
  });

  test("the query asks for & and 'and' alike", () {
    final uri = musicBrainzArtistUri("Above & Beyond");
    expect(uri.path, "/ws/2/artist");
    expect(uri.queryParameters["query"], contains('"Above and Beyond"'));
  });

  test("a 503 is tried once more", () async {
    final responses = [
      const LookupResponse(503, ""),
      LookupResponse(200, answer("AC/DC")),
    ];
    final lookup = ArtistLookup(
      http: (uri, {form}) async => responses.removeAt(0),
      gate: gate(),
      wait: (_) async {},
    );
    final result = await lookup("AC/DC");
    expect(result.value, isTrue);
  });

  test("offline is a failure that does not repeat the name", () async {
    final lookup = ArtistLookup(
      http: (uri, {form}) async => throw HttpException("closed", uri: uri),
      gate: gate(),
    );
    final result = await lookup("Secret Band");
    expect(result.isSuccess, isFalse);
    expect("${result.error}", isNot(contains("Secret")));
  });
}
