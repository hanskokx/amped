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
  });

  final HomeWidgetPlayState state;
  final String title;
  final String artist;

  /// The picture file of the cover.
  final String? coverPath;

  /// The picture file of the blurred cover.
  final String? backdropPath;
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
      style: style,
      colors: colors,
    );
  }
}
