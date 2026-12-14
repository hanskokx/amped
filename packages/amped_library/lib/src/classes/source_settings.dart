import "package:flutter/foundation.dart";

/// How an episode is judged to be played.
enum CompletionMode {
  /// Once a share of it was played.
  percent,

  /// Once no more than some time of it is left.
  remaining,
}

/// When a podcast episode counts as played, so that the number of new
/// episodes follows how people really listen: not every episode is heard to
/// the last second.
@immutable
class PodcastCompletion {
  const PodcastCompletion({
    this.mode = CompletionMode.percent,
    this.percent = 90,
    this.remaining = const Duration(minutes: 1),
  });

  final CompletionMode mode;

  /// The share played, in percent, for [CompletionMode.percent]; at least
  /// [minPercent].
  final int percent;

  /// The time left, for [CompletionMode.remaining].
  final Duration remaining;

  /// The least share that can be chosen: less would call episodes played
  /// that were hardly heard.
  static const minPercent = 75;

  static const percentChoices = [75, 80, 85, 90, 95, 100];

  static const remainingChoices = [
    Duration(seconds: 10),
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 2),
    Duration(minutes: 5),
    Duration(minutes: 10),
  ];

  /// An episode of [duration] that was played to [position].
  bool isCompleted({required Duration position, required Duration duration}) =>
      switch (mode) {
        CompletionMode.percent =>
          position.inMilliseconds >=
              duration.inMilliseconds * percent.clamp(minPercent, 100) / 100,
        CompletionMode.remaining => duration - position <= remaining,
      };

  /// An episode that was played [progress] of the way (0 to 1), when it is
  /// [duration] long (null when that isn't known: then only played to the
  /// very end counts for [CompletionMode.remaining]).
  bool isCompletedAt(double progress, Duration? duration) {
    if (progress >= 1) return true;
    return switch (mode) {
      CompletionMode.percent =>
        progress >= percent.clamp(minPercent, 100) / 100,
      CompletionMode.remaining =>
        duration != null &&
            duration.inMilliseconds * (1 - progress) <=
                remaining.inMilliseconds,
    };
  }

  PodcastCompletion copyWith({
    CompletionMode? mode,
    int? percent,
    Duration? remaining,
  }) => PodcastCompletion(
    mode: mode ?? this.mode,
    percent: percent ?? this.percent,
    remaining: remaining ?? this.remaining,
  );

  Map<String, dynamic> toJson() => {
    "mode": mode.name,
    "percent": percent,
    "remainingSeconds": remaining.inSeconds,
  };

  // ignore: prefer_constructors_over_static_methods
  static PodcastCompletion fromJson(Map<String, dynamic>? json) {
    const usual = PodcastCompletion();
    if (json == null) return usual;
    final percent = json["percent"];
    final seconds = json["remainingSeconds"];
    return PodcastCompletion(
      mode: CompletionMode.values.firstWhere(
        (mode) => mode.name == json["mode"],
        orElse: () => usual.mode,
      ),
      // Saved before there was a least, or by hand: brought into range.
      percent: percent is int ? percent.clamp(minPercent, 100) : usual.percent,
      remaining: seconds is int && seconds >= 0
          ? Duration(seconds: seconds)
          : usual.remaining,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PodcastCompletion &&
      other.mode == mode &&
      other.percent == percent &&
      other.remaining == remaining;

  @override
  int get hashCode => Object.hash(mode, percent, remaining);
}

/// What can be set for each remote source.
@immutable
class SourceSettings {
  const SourceSettings({
    this.refreshAtStartup = true,
    this.refreshWhileRunning = true,
    this.refreshInBackground = true,
    this.refreshEvery = const Duration(minutes: 15),
    this.refreshFirst = const Duration(seconds: 30),
    this.completion = const PodcastCompletion(),
    this.autoDownload = false,
    this.keepEpisodes = defaultKeepEpisodes,
    this.deleteListened = false,
    this.notifyNewEpisodes = true,
  });

  /// The usual settings for a source of its kind: podcasts are looked at
  /// again in the background, the (much larger) music sources are not
  /// unless asked.
  const SourceSettings.music()
    : refreshAtStartup = false,
      refreshWhileRunning = false,
      refreshInBackground = false,
      refreshEvery = const Duration(minutes: 15),
      refreshFirst = const Duration(seconds: 30),
      completion = const PodcastCompletion(),
      autoDownload = false,
      keepEpisodes = defaultKeepEpisodes,
      deleteListened = false,
      notifyNewEpisodes = true;

  /// The usual settings for a podcast source (which refreshes) or another
  /// kind of source.
  // ignore: prefer_constructors_over_static_methods
  static SourceSettings usualFor({required bool podcast}) =>
      podcast ? const SourceSettings() : const SourceSettings.music();

  /// Whether the source is looked at once each time the app starts (after
  /// [refreshFirst]).
  final bool refreshAtStartup;

  /// Whether it is looked at again every [refreshEvery] while the app runs.
  final bool refreshWhileRunning;

  /// Whether the system looks at it, about every [refreshEvery], also when
  /// the app isn't running (Android and iOS).
  final bool refreshInBackground;

  /// Whether the source is refreshed in any way.
  bool get refreshes =>
      refreshAtStartup || refreshWhileRunning || refreshInBackground;

  /// How often, while the app runs and in the background.
  final Duration refreshEvery;

  /// How long after the app starts the first time is.
  final Duration refreshFirst;

  /// When an episode counts as played (podcast sources).
  final PodcastCompletion completion;

  /// Whether new episodes are downloaded for offline listening.
  final bool autoDownload;

  /// How many of the newest automatically downloaded episodes are kept on
  /// disk; older ones are deleted. [keepAllEpisodes] keeps them all.
  final int keepEpisodes;

  /// Whether a downloaded episode is deleted from this device once it counts
  /// as played (see [completion]). Off unless asked for.
  final bool deleteListened;

  /// Whether a refresh that finds new episodes says so in a notification.
  /// The notifications of new episodes must also be on in the app's
  /// preferences, or none is shown.
  final bool notifyNewEpisodes;

  static const defaultKeepEpisodes = 5;
  static const keepAllEpisodes = 0;
  static const keepChoices = [1, 3, 5, 10, 25, keepAllEpisodes];

  /// The intervals offered.
  static const intervals = [
    Duration(minutes: 5),
    Duration(minutes: 10),
    Duration(minutes: 15),
    Duration(minutes: 30),
    Duration(hours: 1),
    Duration(hours: 2),
    Duration(hours: 6),
    Duration(hours: 12),
    Duration(days: 1),
  ];

  /// The least the system lets a background task wait between runs
  /// (Android's WorkManager; iOS decides for itself, and later).
  static const shortestBackground = Duration(minutes: 15);

  /// The delays after starting offered.
  static const startDelays = [
    Duration(seconds: 10),
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 5),
  ];

  SourceSettings copyWith({
    bool? refreshAtStartup,
    bool? refreshWhileRunning,
    bool? refreshInBackground,
    Duration? refreshEvery,
    Duration? refreshFirst,
    PodcastCompletion? completion,
    bool? autoDownload,
    int? keepEpisodes,
    bool? deleteListened,
    bool? notifyNewEpisodes,
  }) => SourceSettings(
    refreshAtStartup: refreshAtStartup ?? this.refreshAtStartup,
    refreshWhileRunning: refreshWhileRunning ?? this.refreshWhileRunning,
    refreshInBackground: refreshInBackground ?? this.refreshInBackground,
    refreshEvery: refreshEvery ?? this.refreshEvery,
    refreshFirst: refreshFirst ?? this.refreshFirst,
    completion: completion ?? this.completion,
    autoDownload: autoDownload ?? this.autoDownload,
    keepEpisodes: keepEpisodes ?? this.keepEpisodes,
    deleteListened: deleteListened ?? this.deleteListened,
    notifyNewEpisodes: notifyNewEpisodes ?? this.notifyNewEpisodes,
  );

  Map<String, dynamic> toJson() => {
    "refreshAtStartup": refreshAtStartup,
    "refreshWhileRunning": refreshWhileRunning,
    "refreshInBackground": refreshInBackground,
    "refreshMinutes": refreshEvery.inMinutes,
    "refreshFirstSeconds": refreshFirst.inSeconds,
    "completion": completion.toJson(),
    "autoDownload": autoDownload,
    "keepEpisodes": keepEpisodes,
    "deleteListened": deleteListened,
    "notifyNewEpisodes": notifyNewEpisodes,
  };

  /// The saved settings; [usual] stands for what is missing or unusable.
  // ignore: prefer_constructors_over_static_methods
  static SourceSettings fromJson(
    Map<String, dynamic>? json,
    SourceSettings usual,
  ) {
    if (json == null) return usual;
    final minutes = json["refreshMinutes"];
    final seconds = json["refreshFirstSeconds"];
    return SourceSettings(
      // Saved before there were three: one switch that meant the first two.
      refreshAtStartup:
          json["refreshAtStartup"] as bool? ??
          json["refresh"] as bool? ??
          usual.refreshAtStartup,
      refreshWhileRunning:
          json["refreshWhileRunning"] as bool? ??
          json["refresh"] as bool? ??
          usual.refreshWhileRunning,
      refreshInBackground:
          json["refreshInBackground"] as bool? ?? usual.refreshInBackground,
      // A zero would refresh in a tight loop.
      refreshEvery: minutes is int && minutes >= 1
          ? Duration(minutes: minutes)
          : usual.refreshEvery,
      refreshFirst: seconds is int && seconds >= 0
          ? Duration(seconds: seconds)
          : usual.refreshFirst,
      completion: PodcastCompletion.fromJson(
        json["completion"] as Map<String, dynamic>?,
      ),
      autoDownload: json["autoDownload"] as bool? ?? usual.autoDownload,
      keepEpisodes: switch (json["keepEpisodes"]) {
        final int keep when keep >= 0 => keep,
        _ => usual.keepEpisodes,
      },
      deleteListened: json["deleteListened"] as bool? ?? usual.deleteListened,
      notifyNewEpisodes:
          json["notifyNewEpisodes"] as bool? ?? usual.notifyNewEpisodes,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SourceSettings &&
      other.refreshAtStartup == refreshAtStartup &&
      other.refreshWhileRunning == refreshWhileRunning &&
      other.refreshInBackground == refreshInBackground &&
      other.refreshEvery == refreshEvery &&
      other.refreshFirst == refreshFirst &&
      other.completion == completion &&
      other.autoDownload == autoDownload &&
      other.keepEpisodes == keepEpisodes &&
      other.deleteListened == deleteListened &&
      other.notifyNewEpisodes == notifyNewEpisodes;

  @override
  int get hashCode => Object.hash(
    refreshAtStartup,
    refreshWhileRunning,
    refreshInBackground,
    refreshEvery,
    refreshFirst,
    completion,
    autoDownload,
    keepEpisodes,
    deleteListened,
    notifyNewEpisodes,
  );
}
