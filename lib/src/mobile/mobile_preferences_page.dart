import "package:material_ui/material_ui.dart";

import "../features/preferences/screens/pages/skins_pages.dart";
import "mobile_shell.dart";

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
        builder: (context, _) => ListView(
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
            const Divider(),
            _SectionTitle(text.windows),
            SwitchListTile(
              title: Text(text.equalizer),
              value: player.eqOpen,
              onChanged: player.setEqOpen,
            ),
            SwitchListTile(
              title: Text(text.playlistEditor),
              value: player.plOpen,
              onChanged: player.setPlOpen,
            ),
            const Divider(),
            BlurNsfwSkinsTile(nsfw: shell.nsfwSkins),
          ],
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
