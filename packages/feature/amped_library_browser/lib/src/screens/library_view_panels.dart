import "package:flutter/widgets.dart";

import "library_view_toolbar.dart";

/// The panels the Media Library shows now, left to right, which one the arrow
/// keys act on, what each lists to move through, and how each scrolls.
class Panels {
  Panels({required this.changed});

  /// Runs a change and draws again.
  final void Function(VoidCallback change) changed;

  /// The panel the arrow keys act on (by its name: `tracks`, `artists`,
  /// `albums`, `authors`, `series`, `books`, `browser` or `list`).
  String focus = "tracks";

  /// The panels there are now, left to right.
  List<String> names = const ["tracks"];

  /// What each panel lists, to move through.
  Map<String, List<PaneRow>> rows = {};

  /// The names each list panel lists (its "All" row aside), for what picks
  /// them all.
  Map<String, List<String>> items = {};

  /// How each panel scrolls.
  final Map<String, ScrollController> scrolls = {};

  ScrollController scrollOf(String pane) =>
      scrolls.putIfAbsent(pane, ScrollController.new);

  /// Keeps a panel and its scroll where it is when the tree around it is
  /// rebuilt differently (the details panel appearing under it): a scroll
  /// controller must not be on two lists at once.
  final Map<String, GlobalKey> keys = {};

  Key keyOf(String pane) => keys.putIfAbsent(pane, GlobalKey.new);

  void focusOn(String pane) {
    if (focus == pane) return;
    changed(() => focus = pane);
  }
}
