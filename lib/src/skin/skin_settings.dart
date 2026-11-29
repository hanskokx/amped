import "package:shared_preferences/shared_preferences.dart";

import "../app/modern_host.dart";
import "skin_color_themes.dart";

/// What was saved for one skin: its scripts' settings and options, its window
/// sizes, layouts and open panels, and the color theme chosen for it. Color
/// themes the user made, and settings that skins share, are not part of it.
abstract final class SkinSettings {
  /// The keys among [saved] that belong to [skin]. [others] are the names of
  /// the other skins: one of them may start with [skin]'s name.
  static Set<String> keysOf(
    Iterable<String> saved, {
    required String skin,
    Iterable<String> others = const [],
  }) {
    // Each place a skin's name is part of a key, up to what follows it.
    List<String> prefixes(String name) => [
      ShellWasabiHost.privateKey(name, "").replaceFirst(RegExp(r"\.$"), "/"),
      "amped.extra_open.$name/",
      "amped.modern_layout.$name/",
      "wasabi.size.$name.",
    ];
    final mine = prefixes(skin);
    final longer = [
      for (final other in others)
        if (other.length > skin.length) ...prefixes(other),
    ];
    return {
      for (final key in saved)
        if (key == SkinColorThemes.themeKey(skin) ||
            (mine.any(key.startsWith) && !longer.any(key.startsWith)))
          key,
    };
  }

  /// Whether anything is saved for [skin].
  static Future<bool> any(String skin, {Iterable<String> others = const []}) =>
      SharedPreferences.getInstance().then(
        (prefs) =>
            keysOf(prefs.getKeys(), skin: skin, others: others).isNotEmpty,
      );

  /// Forgets what was saved for [skin].
  static Future<void> reset(
    String skin, {
    Iterable<String> others = const [],
  }) async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in keysOf(prefs.getKeys(), skin: skin, others: others)) {
      await prefs.remove(key);
    }
  }
}
