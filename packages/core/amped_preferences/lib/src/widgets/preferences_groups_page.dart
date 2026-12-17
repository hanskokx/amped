import "package:material_ui/material_ui.dart";

import "../contracts/preference_group.dart";
import "../preferences_page.dart";
import "preferences_group_view.dart";
import "preferences_page_header.dart";

/// A page of the Preferences dialog built from its groups: the page header —
/// the icon and name the sidebar shows the page by — then each group as a
/// [PreferencesGroupView], in order. Features hand their groups over; the
/// page is the same whatever the groups are.
class PreferencesGroupsPage extends StatelessWidget {
  const PreferencesGroupsPage({
    required this.icon,
    required this.title,
    required this.groups,
    this.hint,
    super.key,
  });

  /// The page's icon — the one the sidebar shows the page by.
  final IconData icon;

  /// The page's name, in the header.
  final String title;

  /// A line of explanation under the header, if the page has one.
  final String? hint;

  /// The page's groups, in order.
  final List<PreferenceGroup> groups;

  @override
  Widget build(BuildContext context) => PreferencesList(
    children: [
      PreferencesPageHeader(icon: icon, text: title, hint: hint),
      const SizedBox(height: 16),
      for (final group in groups) ...[
        PreferencesGroupView(group: group),
        const SizedBox(height: 16),
      ],
    ],
  );
}
