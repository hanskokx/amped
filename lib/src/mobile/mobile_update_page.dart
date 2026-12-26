import "dart:async";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_updates/amped_updates.dart";
import "package:material_ui/material_ui.dart";
import "package:url_launcher/url_launcher.dart";

/// The update screen on a phone: what the desktop's update window says, on a
/// page. Buy Me a Coffee is left to the main menu.
class MobileUpdatePage extends StatelessWidget {
  const MobileUpdatePage({required this.updates, super.key});

  final UpdatesBloc updates;

  @override
  Widget build(BuildContext context) => PlatformScaffold(
    appBar: PlatformAppBar(),
    body: SafeArea(
      child: UpdatesFlow(
        bloc: updates,
        offersCoffee: false,
        onClose: () => Navigator.of(context).pop(),
        onOpenLink: (url) => unawaited(
          launchUrl(url, mode: LaunchMode.externalApplication),
        ),
      ),
    ),
  );
}
