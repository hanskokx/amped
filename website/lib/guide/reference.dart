import "dart:convert";
import "dart:io";

import "package:amped_website/common/links.dart";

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
    "modern-fonts",
    "script-anatomy",
    "events-and-handlers",
    "attaching-scripts",
    "animation",
    "drawers",
  ];

  /// The page that has the guide [id], for a link on the page at [from]: that
  /// page where it has the guide, for both kinds of skin have some.
  static String pageOf(String id, {required String from}) {
    final bool classic = SkinKind.classic.guides.contains(id);
    final bool modern = SkinKind.modern.guides.contains(id);
    if (classic && modern) return from;
    return classic ? Links.classicSkinGuide : Links.modernSkinGuide;
  }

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

/// The two kinds of skin, each with a page of the guide.
enum SkinKind {
  classic("Classic skins", Links.classicSkinGuide),
  modern("Modern skins", Links.modernSkinGuide);

  const SkinKind(this.title, this.path);

  final String title;
  final String path;

  /// What its page shows, in order. Cursors are drawn the same way for both.
  List<String> get guides => switch (this) {
    classic => SkinReference.classicGuides,
    modern => const [...SkinReference.modernGuides, "cursors"],
  };
}
