import "package:material_ui/material_ui.dart";

import "../contracts/skin_studio_host.dart";
import "../controller/skin_studio_controller.dart";
import "../screens/skin_studio_view.dart";
import "../screens/studio_start_page.dart";

/// The way into the skin studio: the window's body, given the project's
/// controller and the host that saves and exports. With no controller, no skin
/// is open and the body is the start page. The host decides what closing the
/// window means.
class SkinStudioFlow extends StatelessWidget {
  const SkinStudioFlow({
    required this.controller,
    required this.host,
    super.key,
  });

  final SkinStudioController? controller;
  final SkinStudioHost host;

  @override
  Widget build(BuildContext context) {
    return switch (controller) {
      final open? => SkinStudioView(
        key: ObjectKey(open),
        controller: open,
        host: host,
      ),
      null => SkinStudioStartPage(host: host),
    };
  }
}
