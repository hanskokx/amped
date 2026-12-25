import "package:flutter/widgets.dart";

import "../services/vis_host.dart";
import "../widgets/vis_window.dart";

/// The visualization window's picture: the way into what the running
/// plugins draw. The [host] runs the plugins and says what a click or a
/// double-click means; [fullscreen] fills the screen with no pointer, and a
/// double-click in the picture switches between the two.
class VisFlow extends StatelessWidget {
  const VisFlow({
    required this.host,
    required this.fullscreen,
    this.showPointer = false,
    super.key,
  });

  /// Runs the visualizer plugins and feeds the picture.
  final VisHost host;

  /// Whether the picture fills the screen with no pointer.
  final bool fullscreen;

  /// Whether the pointer shows over a full-screen picture, as while there
  /// are controls to point at.
  final bool showPointer;

  @override
  Widget build(BuildContext context) => VisWindowContent(
    host: host,
    fullscreen: fullscreen,
    showPointer: showPointer,
  );
}
