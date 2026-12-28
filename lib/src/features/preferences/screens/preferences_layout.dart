import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

import "preferences_sidebar.dart";

/// The page tree beside the page it shows. Tab stays on one side until it has
/// been through all of it: ordered together, by where they are on screen, the
/// tree's entries would come between a page's fields.
class PreferencesLayout extends StatelessWidget {
  const PreferencesLayout({
    required this.sidebar,
    required this.page,
    this.divided = true,
    super.key,
  });

  final Widget sidebar;
  final Widget page;

  /// Whether a line parts the two. Glass needs none.
  final bool divided;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // A window is first made far smaller than it ends up. Nothing fits in
      // it yet, and laying out then only throws.
      if (constraints.maxWidth < _smallest ||
          constraints.maxHeight < PreferencesSidebar.coffeeHeight) {
        return const SizedBox.shrink();
      }
      return Row(
        children: [
          FocusTraversalGroup(child: sidebar),
          if (divided) const PlatformVerticalDivider(width: 1),
          Expanded(
            child: FocusTraversalGroup(child: page),
          ),
        ],
      );
    },
  );

  /// The sidebar and the divider, and a little for the page.
  static const double _smallest = 240;
}
