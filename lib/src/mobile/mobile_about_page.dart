import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

import "../dialogs/about_window.dart";
import "mobile_shell.dart";

/// The About screen: what the desktop's About window says, on a page.
class MobileAboutPage extends StatelessWidget {
  const MobileAboutPage({required this.shell, super.key});

  final MobileShell shell;

  @override
  Widget build(BuildContext context) {
    return PlatformScaffold(
      appBar: PlatformAppBar(title: Text(shell.localizations.aboutAmpedTitle)),
      body: const SafeArea(
        child: AboutPage(offersCoffee: false, fillHeight: true),
      ),
    );
  }
}
