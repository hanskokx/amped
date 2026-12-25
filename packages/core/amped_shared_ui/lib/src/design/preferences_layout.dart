import "dart:math";

import "package:material_ui/material_ui.dart";

/// The widest a Preferences page's contents get. In a big window a page is a
/// readable column in the middle of the space beside the sidebar, not rows
/// stretched edge to edge.
const double maxPreferencesWidth = 800;

/// A page of side-by-side panes, which has no one list to pad, held to
/// [maxPreferencesWidth] and in the middle of the space it has. Its panes
/// scroll inside the column, so their bars are the column's.
class PreferencesColumn extends StatelessWidget {
  const PreferencesColumn({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: maxPreferencesWidth),
      child: child,
    ),
  );
}

/// A Preferences page's list: as wide as the space it has, so its scroll bar
/// is at the edge of the window, with [maxPreferencesWidth] of rows in the
/// middle. The margins are the list's own padding, so the wheel and a swipe
/// in them scroll it too.
class PreferencesList extends StatelessWidget {
  const PreferencesList({
    required this.children,
    this.padding = const EdgeInsets.all(12),
    super.key,
  });

  final List<Widget> children;

  /// The space around the rows, besides the margins that center them.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => ListView(
      padding:
          padding +
          EdgeInsets.fromLTRB(
            max(0.0, (box.maxWidth - maxPreferencesWidth) / 2),
            0,
            max(0.0, (box.maxWidth - maxPreferencesWidth) / 2),
            // Where the screen has a bottom inset the caller leaves open, the
            // rows end clear of it; they scroll under it until then.
            MediaQuery.paddingOf(context).bottom,
          ),
      children: children,
    ),
  );
}
