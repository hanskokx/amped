import "dart:async";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:flutter/foundation.dart";

import "../player/tag_cache.dart";

/// The ratings that servers keep.
abstract interface class ServerRatings implements Listenable {
  /// Whether the rating of [location] is kept by its server.
  bool keepsRatings(String location);

  /// The stars its server has for [location], 0 when none.
  int ratingOf(String location);

  /// Rates [locations], all kept by servers, with [stars]; 0 removes their
  /// ratings. Never throws: what a server doesn't take stays as it was.
  Future<void> setRatings(Iterable<String> locations, int stars);
}

/// The user's star ratings of songs, videos and episodes. An item of a
/// server that keeps ratings is rated there; any other (a local file, a URL,
/// a podcast feed's episode) in Amped's own database.
class Ratings extends ArcaneService {
  Ratings(this._storeOf, {this.servers}) {
    servers?.addListener(_changed);
  }

  /// The store, which may open after this does; null while there is none.
  final RatingStore? Function() _storeOf;

  final ServerRatings? servers;

  /// The ratings kept here, by location.
  final Map<String, int> _stars = {};

  /// What was rated before [load] read the store, which is newer than it.
  final Set<String> _rated = {};
  bool _disposed = false;

  /// Reads the ratings kept here.
  Future<void> load() async {
    try {
      final stored = await _storeOf()?.ratings();
      if (_disposed || stored == null) return;
      for (final entry in stored.entries) {
        if (!_rated.contains(entry.key)) _stars[entry.key] = entry.value;
      }
      notifyListeners();
    } on Object catch (error) {
      Arcane.log(
        "Could not read the ratings",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "Ratings",
      );
    }
  }

  /// The stars (1 to [maxRating]) of [location], 0 when it isn't rated.
  int ratingOf(String location) {
    final servers = this.servers;
    return servers != null && servers.keepsRatings(location)
        ? servers.ratingOf(location)
        : _stars[location] ?? 0;
  }

  /// Rates [locations] with [stars] (1 to [maxRating]); 0 removes their
  /// ratings. Never throws.
  Future<void> rate(Iterable<String> locations, int stars) async {
    final value = stars.clamp(0, maxRating);
    final here = <String>[];
    final there = <String>[];
    for (final location in locations.toSet()) {
      (servers?.keepsRatings(location) ?? false ? there : here).add(location);
    }
    final written = <Future<void>>[];
    if (here.isNotEmpty) {
      for (final location in here) {
        _rated.add(location);
        value > 0 ? _stars[location] = value : _stars.remove(location);
      }
      _changed();
      written.add(_save(here, value));
    }
    if (there.isNotEmpty) written.add(servers!.setRatings(there, value));
    await Future.wait(written);
  }

  Future<void> _save(List<String> locations, int stars) async {
    try {
      await _storeOf()?.saveRatings(locations, stars);
    } on Object catch (error) {
      Arcane.log(
        "Could not keep the rating",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "Ratings",
      );
    }
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    servers?.removeListener(_changed);
    super.dispose();
  }
}
