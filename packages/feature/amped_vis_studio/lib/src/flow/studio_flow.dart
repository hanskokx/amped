import "package:flutter/widgets.dart";

import "../model/controller.dart";
import "../studio_view.dart";

/// The visualizer studio as the app opens it: the way into the dialog that
/// shows a preset's code beside the preset running. The host owns the
/// [controller] and the backend behind it; the studio does the rest. The
/// website mounts the package's StudioApp instead, which adds the app
/// scaffolding — shortcuts, text editing and focus — around the same view.
class StudioFlow extends StatelessWidget {
  const StudioFlow({required this.controller, super.key});

  /// What is open, what is being edited, and what may be saved.
  final StudioController controller;

  @override
  Widget build(BuildContext context) => StudioView(controller: controller);
}
