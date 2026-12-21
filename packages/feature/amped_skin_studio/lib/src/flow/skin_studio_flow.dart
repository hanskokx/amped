import "package:material_ui/material_ui.dart";

import "../contracts/skin_studio_host.dart";
import "../controller/skin_studio_controller.dart";
import "../screens/skin_studio_view.dart";

/// The way into the skin studio: the window's body, given the project's
/// controller and the host that saves and exports. The host decides what
/// closing the window means.
class SkinStudioFlow extends StatelessWidget {
  const SkinStudioFlow({
    required this.controller,
    required this.host,
    super.key,
  });

  final SkinStudioController controller;
  final SkinStudioHost host;

  @override
  Widget build(BuildContext context) {
    return SkinStudioView(controller: controller, host: host);
  }
}
