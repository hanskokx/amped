import "package:flutter/foundation.dart" show immutable;
import "package:shared_preferences/shared_preferences.dart";

/// What the mini-player at the top of the tray menu shows.
@immutable
class TrayMiniPlayerPrefs {
  const TrayMiniPlayerPrefs({
    this.enabled = true,
    this.artwork = true,
    this.progress = true,
  });

  static const String _enabledKey = "amped.tray_mini_player";
  static const String _artworkKey = "amped.tray_mini_player_artwork";
  static const String _progressKey = "amped.tray_mini_player_progress";

  /// Whether the tray menu starts with the mini-player at all.
  final bool enabled;

  /// Whether the track's cover is shown beside its title.
  final bool artwork;

  /// Whether the elapsed time and progress bar are shown.
  final bool progress;

  /// The saved choices: everything on until the user says otherwise.
  factory TrayMiniPlayerPrefs.load(SharedPreferences prefs) =>
      TrayMiniPlayerPrefs(
        enabled: prefs.getBool(_enabledKey) ?? true,
        artwork: prefs.getBool(_artworkKey) ?? true,
        progress: prefs.getBool(_progressKey) ?? true,
      );

  Future<void> save(SharedPreferences prefs) async {
    await prefs.setBool(_enabledKey, enabled);
    await prefs.setBool(_artworkKey, artwork);
    await prefs.setBool(_progressKey, progress);
  }

  TrayMiniPlayerPrefs copyWith({
    bool? enabled,
    bool? artwork,
    bool? progress,
  }) => TrayMiniPlayerPrefs(
    enabled: enabled ?? this.enabled,
    artwork: artwork ?? this.artwork,
    progress: progress ?? this.progress,
  );

  @override
  bool operator ==(Object other) =>
      other is TrayMiniPlayerPrefs &&
      other.enabled == enabled &&
      other.artwork == artwork &&
      other.progress == progress;

  @override
  int get hashCode => Object.hash(enabled, artwork, progress);
}
