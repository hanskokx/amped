import "dart:async";

import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:material_ui/material_ui.dart";

import "mobile_shell.dart";
import "mobile_sources_page.dart";

/// The settings that apply on a phone or tablet.
class MobilePreferencesPage extends StatelessWidget {
  const MobilePreferencesPage({required this.shell, super.key});

  final MobileShell shell;

  @override
  Widget build(BuildContext context) {
    final text = shell.localizations;
    final player = shell.player;
    return Scaffold(
      appBar: AppBar(title: Text(text.mobilePreferencesTitle)),
      body: ListenableBuilder(
        listenable: player,
        builder: (context, _) => ContentWidthList(
          builder: (padding) => ListView(
            padding: padding,
            children: [
              _SectionTitle(text.playback),
              SwitchListTile(
                title: Text(text.mobileCrossfade),
                value: player.crossfade,
                onChanged: player.setCrossfade,
              ),
              SwitchListTile(
                title: Text(text.mobileShowTimeRemaining),
                value: player.timeRemaining,
                onChanged: (_) => player.toggleTimeRemaining(),
              ),
              SwitchListTile(
                title: Text(text.autoResume),
                subtitle: Text(text.autoResumeHint),
                value: player.autoResume,
                onChanged: player.setAutoResume,
              ),
              _SectionTitle(text.mobileMediaSources),
              ListTile(
                key: const ValueKey("preferences-sources"),
                title: Text(text.mobileManageSources),
                subtitle: Text(text.mobileManageSourcesHint),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => unawaited(
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => MobileSourcesPage(shell: shell),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
    child: Text(title, style: Theme.of(context).textTheme.titleSmall),
  );
}
