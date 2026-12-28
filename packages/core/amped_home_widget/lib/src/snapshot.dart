import "dart:convert";

import "colors.dart";

/// Whether the player is playing.
enum HomeWidgetPlayState { playing, paused, stopped }

/// What the app last told its home widgets.
class HomeWidgetSnapshot {
  const HomeWidgetSnapshot({
    required this.style,
    required this.colors,
    this.state = HomeWidgetPlayState.stopped,
    this.title = "",
    this.artist = "",
    this.coverPath,
    this.backdropPath,
    this.skinPaths = const {},
  });

  final HomeWidgetPlayState state;
  final String title;
  final String artist;

  /// The picture file of the cover.
  final String? coverPath;

  /// The picture file of the blurred cover.
  final String? backdropPath;

  /// The picture files of the skin's pieces, by name; empty outside
  /// [HomeWidgetStyle.skin].
  final Map<String, String> skinPaths;
  final HomeWidgetStyle style;
  final HomeWidgetColors colors;

  /// The form of [toJson] this release reads.
  static const int version = 1;

  Map<String, Object?> toJson() => {
    "version": version,
    "state": state.name,
    "title": title,
    "artist": artist,
    "cover": coverPath,
    "backdrop": backdropPath,
    "skin": skinPaths,
    "style": style.name,
    "colors": colors.toJson(),
  };

  /// The snapshot saved as [json], in [style] and [colors] (the saved ones are
  /// out of date by now), or null when it is none.
  static HomeWidgetSnapshot? tryParse(
    String json, {
    required HomeWidgetStyle style,
    required HomeWidgetColors colors,
  }) {
    final Object? read;
    try {
      read = jsonDecode(json);
    } on FormatException {
      return null;
    }
    if (read is! Map || read["version"] != version) return null;
    final Map<Object?, Object?> map = read;
    String? text(String key) => switch (map[key]) {
      final String value => value,
      _ => null,
    };
    return HomeWidgetSnapshot(
      state:
          HomeWidgetPlayState.values.asNameMap()[text("state")] ??
          HomeWidgetPlayState.stopped,
      title: text("title") ?? "",
      artist: text("artist") ?? "",
      coverPath: text("cover"),
      backdropPath: text("backdrop"),
      skinPaths: switch (map["skin"]) {
        final Map<Object?, Object?> pieces => {
          for (final MapEntry(:key, :value) in pieces.entries)
            if (key is String && value is String) key: value,
        },
        _ => const {},
      },
      style: style,
      colors: colors,
    );
  }
}
