import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:material_ui/material_ui.dart";

import "../dialogs/about_window.dart";
import "mobile_shell.dart";

/// The About screen: what the desktop's About window says, on a page.
class MobileAboutPage extends StatelessWidget {
  const MobileAboutPage({required this.shell, super.key});

  final MobileShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(shell.localizations.aboutAmpedTitle)),
      // It scrolls, as a phone on its side is too short for all of it.
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: ContentWidth(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AboutPage(),
                  ListTile(
                    leading: const Icon(Icons.tour_outlined),
                    title: Text(shell.localizations.mobileShowFeatureGuide),
                    onTap: () {
                      Navigator.of(context).pop();
                      shell.replayGuide();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
