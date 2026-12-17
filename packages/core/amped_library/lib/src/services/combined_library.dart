import "package:amped_media_source/amped_media_source.dart";

import "../classes/remote_source_type.dart";

/// One source's tracks, to be combined with those of the other sources.
class SourceTracks {
  const SourceTracks({
    required this.sourceId,
    required this.label,
    required this.tracks,
    this.type,
  });

  final String sourceId;
  final String label;

  /// The kind of server, or null for this device.
  final RemoteSourceType? type;
  final List<TrackTags> tracks;
}

/// A track as one particular source has it.
class SourcedTrack {
  const SourcedTrack({
    required this.sourceId,
    required this.label,
    required this.tags,
    this.type,
  });

  final String sourceId;
  final String label;

  /// The kind of server it is on, or null for this device.
  final RemoteSourceType? type;
  final TrackTags tags;

  String get path => tags.path;
}

/// An item that one or more sources have: the copy that stands for it in the
/// combined library, and every copy there is, in the order of the sources.
class CombinedItem {
  const CombinedItem(this.variants);

  final List<SourcedTrack> variants;

  /// The copy shown in the combined library: the first source's.
  SourcedTrack get primary => variants.first;

  /// Whether more than one source has it, so playing it needs a choice.
  bool get hasChoice => variants.length > 1;

  /// The copy with the best sound, or null when none says how good it is.
  /// Higher bitrate wins, then higher sample rate; a tie has none.
  SourcedTrack? get best {
    int rank(SourcedTrack t) =>
        (t.tags.bitrate ?? 0) * 1000000 + (t.tags.sampleRate ?? 0);
    final ranked = [...variants]..sort((a, b) => rank(b).compareTo(rank(a)));
    if (rank(ranked.first) == 0) return null;
    if (ranked.length > 1 && rank(ranked.first) == rank(ranked[1])) return null;
    return ranked.first;
  }

  /// The copy that [sourceId] has, or null.
  SourcedTrack? from(String sourceId) {
    for (final variant in variants) {
      if (variant.sourceId == sourceId) return variant;
    }
    return null;
  }
}

/// The tracks of several sources of one kind (music, podcasts or books), with
/// the items that more than one source has combined into one.
class CombinedTracks {
  const CombinedTracks._(this.items, this._byPath);

  static const empty = CombinedTracks._([], {});

  /// How far apart two durations may be for the items to be the same one.
  static const durationTolerance = Duration(seconds: 5);

  /// The items, in the order of the sources they were first found in.
  final List<CombinedItem> items;

  final Map<String, CombinedItem> _byPath;

  /// The tags to list in the combined library.
  List<TrackTags> get tracks => [for (final item in items) item.primary.tags];

  /// The item that has a copy at [path], or null.
  CombinedItem? itemAt(String path) => _byPath[path];

  /// Combines [sources], which are listed in the order the user prefers
  /// (the first source's copy stands for an item). Items are the same when
  /// their artist, album and title match, ignoring case, accents of the
  /// common kind, punctuation and spacing, and their durations (when both
  /// are known) are within [durationTolerance]. A track with no title is
  /// never combined, since nothing says what it is.
  factory CombinedTracks.of(List<SourceTracks> sources) {
    final items = <CombinedItem>[];
    final groups = <String, List<List<SourcedTrack>>>{};
    final order = <List<SourcedTrack>>[];
    for (final source in sources) {
      for (final tags in source.tracks) {
        final copy = SourcedTrack(
          sourceId: source.sourceId,
          label: source.label,
          tags: tags,
          type: source.type,
        );
        final key = dedupKey(tags);
        if (key == null) {
          order.add([copy]);
          continue;
        }
        final clusters = groups.putIfAbsent(key, () => []);
        final cluster = clusters
            .where(
              (c) =>
                  _sameLength(c.first.tags.duration, tags.duration) &&
                  // One source lists an item once.
                  c.every((v) => v.sourceId != source.sourceId),
            )
            .firstOrNull;
        if (cluster != null) {
          cluster.add(copy);
        } else {
          final created = [copy];
          clusters.add(created);
          order.add(created);
        }
      }
    }
    final byPath = <String, CombinedItem>{};
    for (final variants in order) {
      final item = CombinedItem(List.unmodifiable(variants));
      items.add(item);
      for (final variant in variants) {
        byPath[variant.path] = item;
      }
    }
    return CombinedTracks._(List.unmodifiable(items), byPath);
  }

  static bool _sameLength(Duration? a, Duration? b) =>
      a == null || b == null || (a - b).abs() <= durationTolerance;

  /// What makes two tracks the same item, or null for a track that is never
  /// combined.
  static String? dedupKey(TrackTags tags) {
    final title = _normalize(tags.title);
    if (title.isEmpty) return null;
    return "${_normalize(tags.artist)}|${_normalize(tags.album)}|$title";
  }

  static final _accents = {
    for (final entry in const {
      "a": "àáâãäåā",
      "c": "çć",
      "e": "èéêëē",
      "i": "ìíîïī",
      "n": "ñ",
      "o": "òóôõöøō",
      "u": "ùúûüū",
      "y": "ýÿ",
    }.entries)
      for (final rune in entry.value.runes)
        String.fromCharCode(rune): entry.key,
  };

  static String _normalize(String? text) {
    if (text == null) return "";
    final buffer = StringBuffer();
    for (final rune in text.toLowerCase().runes) {
      final char = String.fromCharCode(rune);
      final plain = _accents[char] ?? char;
      // Letters and digits of any script stay; spacing and punctuation go.
      if (RegExp(r"[\p{L}\p{N}]", unicode: true).hasMatch(plain)) {
        buffer.write(plain);
      }
    }
    return buffer.toString();
  }
}
