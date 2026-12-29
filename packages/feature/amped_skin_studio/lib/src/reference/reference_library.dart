import "dart:convert";

import "package:flutter/services.dart";

/// The guides for a modern skin, in the order they are listed: the name of each
/// Markdown file under `assets/guides/<language>/`.
const List<String> modernGuideIds = [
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
  "cursors",
];

/// The guides for a classic skin, in the order they are listed.
const List<String> classicGuideIds = [
  "classic-overview",
  "classic-main",
  "classic-equalizer",
  "classic-playlist",
  "classic-other-windows",
  "classic-text-files",
  "cursors",
];

/// Every guide, each once.
final List<String> guideIds = {...modernGuideIds, ...classicGuideIds}.toList();

/// The languages the guides and member descriptions are written in. The first
/// is used for any other.
const List<String> referenceLanguages = ["en"];

/// One how-to of the reference.
class Guide {
  const Guide(this.id, this.title, this.markdown);

  final String id;

  /// The text of the guide's first heading.
  final String title;
  final String markdown;
}

/// What is written by hand in the reference: the guides and what each member of
/// a class is for. The classes themselves come from the language's table.
class ReferenceLibrary {
  ReferenceLibrary(this.guides, this._descriptions, [this._classes = const {}]);

  /// With no guides and no descriptions, while they are not loaded.
  const ReferenceLibrary.empty()
    : guides = const [],
      _descriptions = const {},
      _classes = const {};

  final List<Guide> guides;

  // By lower-cased `class.member`.
  final Map<String, String> _descriptions;

  // By lower-cased class name.
  final Map<String, String> _classes;

  static const String _root = "packages/amped_skin_studio/assets";

  /// Reads the library in [language] from [bundle].
  static Future<ReferenceLibrary> load(
    AssetBundle bundle,
    String language,
  ) async {
    final folder = referenceLanguages.contains(language)
        ? language
        : referenceLanguages.first;
    final guides = <Guide>[];
    for (final id in guideIds) {
      final markdown = await bundle.loadString("$_root/guides/$folder/$id.md");
      final title = markdown.split("\n").first.replaceFirst("# ", "").trim();
      guides.add(Guide(id, title, markdown));
    }
    final members = jsonDecode(
      await bundle.loadString("$_root/reference/$folder/members.json"),
    ) as Map<String, dynamic>;
    final classes = jsonDecode(
      await bundle.loadString("$_root/reference/$folder/classes.json"),
    ) as Map<String, dynamic>;
    return ReferenceLibrary(
      guides,
      {
        for (final MapEntry(:key, :value) in members.entries)
          key.toLowerCase(): value as String,
      },
      {
        for (final MapEntry(:key, :value) in classes.entries)
          key.toLowerCase(): value as String,
      },
    );
  }

  /// What [member] of the class [className] is for, or null when nothing is
  /// written about it. Case does not matter.
  String? describe(String className, String member) =>
      _descriptions["$className.$member".toLowerCase()];

  /// What an object of the class [className] is, or null. Case does not
  /// matter.
  String? describeClass(String className) => _classes[className.toLowerCase()];

  /// The guide called [id], or null.
  Guide? guide(String id) => guides.where((g) => g.id == id).firstOrNull;
}
