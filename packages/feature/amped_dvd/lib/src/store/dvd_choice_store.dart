import "dart:convert";

import "package:amped_storage/amped_storage.dart";

import "../classes/movie_match.dart";

/// What the user or the search settled for a disc, kept by the disc's id, so
/// a disc is known again the next time it is put in.
class DvdChoice {
  const DvdChoice({required this.film, required this.byUser});

  final MovieMatch film;

  /// Whether the user chose it, as against a confident search.
  final bool byUser;
}

class DvdChoiceStore {
  DvdChoiceStore(this._store);

  final KeyValueStore _store;

  static String _key(String discId) => "dvd.film.$discId";

  DvdChoice? load(String discId) {
    final text = _store.getString(_key(discId));
    if (text == null) return null;
    try {
      final json = jsonDecode(text);
      if (json is! Map<String, Object?>) return null;
      final film = json["film"];
      if (film is! Map<String, Object?>) return null;
      return DvdChoice(
        film: MovieMatch.fromJson(film),
        byUser: json["byUser"] == true,
      );
    } on FormatException {
      return null;
    }
  }

  Future<void> save(String discId, DvdChoice choice) => _store.setString(
    _key(discId),
    jsonEncode({"film": choice.film.toJson(), "byUser": choice.byUser}),
  );

  Future<void> forget(String discId) => _store.remove(_key(discId));
}
