import "package:material_ui/material_ui.dart";

/// The page tree beside the page it shows. Tab stays on one side until it has
/// been through all of it: ordered together, by where they are on screen, the
/// tree's entries would come between a page's fields.
class PreferencesLayout extends StatelessWidget {
  const PreferencesLayout({
    required this.sidebar,
    required this.page,
    super.key,
  });

  final Widget sidebar;
  final Widget page;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      FocusTraversalGroup(child: sidebar),
      const VerticalDivider(width: 1),
      Expanded(child: FocusTraversalGroup(child: page)),
    ],
  );
}
