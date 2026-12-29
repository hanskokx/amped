import "dart:convert";
import "dart:io";

/// The skin studio's reference, read from its package while the site is built,
/// so the guide says what the studio says.
abstract class SkinReference {
  static const String _assets = "../packages/feature/amped_skin_studio/assets";

  /// The guides of a classic skin, by the names of their files, in order.
  static const List<String> classicGuides = [
    "classic-overview",
    "classic-main",
    "classic-equalizer",
    "classic-playlist",
    "classic-other-windows",
    "classic-text-files",
    "cursors",
  ];

  /// The guides of a modern skin that the classic ones don't list.
  static const List<String> modernGuides = [
    "modern-overview",
    "modern-bitmaps",
    "modern-windows",
    "modern-controls",
    "script-anatomy",
    "events-and-handlers",
    "attaching-scripts",
    "animation",
    "drawers",
  ];

  static String guide(String id) => File("$_assets/guides/en/$id.md").readAsStringSync();

  /// What is written about the classes (`classes`) or their members
  /// (`members`), by lower-cased name.
  static Map<String, String> descriptions(String file) {
    final Object? json = jsonDecode(File("$_assets/reference/en/$file.json").readAsStringSync());
    return {
      for (final MapEntry(:key, :value) in (json! as Map<String, dynamic>).entries) key.toLowerCase(): value as String,
    };
  }
}
