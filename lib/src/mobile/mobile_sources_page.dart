import "dart:async";

import "package:material_ui/material_ui.dart";

import "../features/preferences/screens/pages/library_preferences_page.dart";
import "../features/remote_source/widgets/source_panel.dart";
import "device_music.dart";
import "mobile_library_page.dart" show folderName;
import "mobile_shell.dart";

/// The Media Library's sources: music on the phone and the remote sources
/// (Plex, Jellyfin...), added from one list of choices. The forms are the
/// desktop's.
class MobileSourcesPage extends StatelessWidget {
  const MobileSourcesPage({required this.shell, super.key});

  final MobileShell shell;

  @override
  Widget build(BuildContext context) {
    final text = shell.localizations;
    return Scaffold(
      appBar: AppBar(title: Text(text.mediaLibrary)),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([?shell.music]),
          builder: (context, _) {
            final music = shell.music;
            return RemoteSourcesView(
              sources: shell.sources,
              handheld: true,
              localSources: [
                if (music is FolderMusic)
                  for (final folder in music.folders)
                    SourcePanel(
                      key: ValueKey(folder),
                      child: ListTile(
                        leading: const Icon(Icons.folder),
                        title: Text(folderName(folder)),
                        subtitle: Text(folder),
                        trailing: IconButton(
                          tooltip: text.delete,
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => unawaited(music.remove(folder)),
                        ),
                      ),
                    ),
              ],
              localChoices: [
                if (music is FolderMusic)
                  _Choice(
                    icon: Icons.folder,
                    title: text.mobileFolderSource,
                    description: text.mobileFolderSourceHint,
                    onTap: () => unawaited(shell.addMusicFolder()),
                  ),
                // There without being added, once the app may read it.
                if (music is MusicAppLibrary && !(music.allowed ?? false))
                  _Choice(
                    icon: Icons.smartphone,
                    title: text.mobileMusicLibrary,
                    description: text.mobileMusicLibraryHint,
                    onTap: () => unawaited(_allow(music)),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Asks for the Music library; the system asks only once, after which its
  /// settings are where it is allowed.
  Future<void> _allow(MusicAppLibrary music) async {
    await music.load();
    if (music.allowed == false) await shell.bridge.openSettings();
  }
}

/// A source on this device, among the kinds that can be added.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SourcePanel(
    onTap: onTap,
    child: ListTile(
      leading: Icon(icon, size: 32),
      title: Text(title),
      subtitle: Text(description),
    ),
  );
}
