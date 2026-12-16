import "package:flutter/foundation.dart" show immutable;
import "package:material_ui/material_ui.dart" show IconData;

import "preference_item.dart";

/// A titled section of preferences: an icon, a name, an optional hint, and
/// the items under it, in order. A feature builds its groups from the
/// settings it owns, bound to them; the app composes the groups into pages,
/// and each platform renders them its own way.
@immutable
final class PreferenceGroup {
  const PreferenceGroup({
    required this.id,
    required this.title,
    required this.icon,
    required this.items,
    this.hint,
  });

  /// What the group is called by, stable between runs: the handle the app
  /// and the tests use, not something shown.
  final String id;

  /// The group's name, as shown.
  final String title;

  /// The picture beside the name.
  final IconData icon;

  /// A line of explanation under the title, if it has one.
  final String? hint;

  /// The group's items, in the order they are shown.
  final List<PreferenceItem> items;
}

/// Which platform a preference is for. The app registers the pages and the
/// groups of each platform; a group that only means something on one of them
/// is left out of the other's registry.
enum PreferencePlatform { desktop, mobile }
