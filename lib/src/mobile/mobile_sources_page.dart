import "dart:async";

import "package:amped_library/amped_library.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:material_ui/material_ui.dart";

import "../features/preferences/screens/pages/library_preferences_page.dart";
import "device_music.dart";
import "mobile_library_view.dart" show folderName;
import "mobile_shell.dart";

/// The Media Library's sources: music on the phone and the remote sources
/// (Plex, Jellyfin...), added from one list of choices. The forms are the
/// desktop's.
class MobileSourcesPage extends StatelessWidget {
  const MobileSourcesPage({
    required this.shell,
    this.adding = false,
    this.editing,
    super.key,
  });

  final MobileShell shell;

  /// Whether it is only for adding a server: it opens on the kinds there
  /// are, and closes when done.
  final bool adding;

  /// The server it is only for editing, or null. It closes when done.
  final RemoteSourceConfig? editing;

  @override
  Widget build(BuildContext context) {
    final text = shell.localizations;
    return Scaffold(
      appBar: AppBar(title: Text(text.mobileMediaSources)),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([?shell.music]),
          builder: (context, _) {
            final music = shell.music;
            final direct = adding || editing != null;
            return RemoteSourcesView(
              sources: shell.sources,
              handheld: true,
              startPicking: adding,
              startEditing: editing,
              onClose: direct ? () => Navigator.of(context).pop() : null,
              localSources: [
                // The Music library is a source without being added.
                if (music is MusicAppLibrary)
                  SourcePanel(
                    key: const ValueKey("music-library"),
                    onTap: () => unawaited(
                      music.allowed ?? false
                          ? shell.bridge.openSettings()
                          : _allow(music),
                    ),
                    child: ListTile(
                      leading: const Icon(Icons.smartphone),
                      title: Text(text.mobileMusicLibrary),
                      subtitle: Text(
                        music.allowed ?? false
                            ? text.mobileMusicLibraryHint
                            : text.mobileAllowMusic,
                      ),
                      // Where access is given and taken back.
                      trailing: IconButton(
                        tooltip: text.mobileSettings,
                        icon: const Icon(Icons.settings_outlined),
                        onPressed: () => unawaited(shell.bridge.openSettings()),
                      ),
                    ),
                  ),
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
                if (!direct && music is FolderMusic)
                  _Choice(
                    icon: Icons.folder,
                    title: text.mobileFolderSource,
                    description: text.mobileFolderSourceHint,
                    onTap: () => unawaited(shell.addMusicFolder()),
                  ),
                // There without being added, once the app may read it.
                if (!direct &&
                    music is MusicAppLibrary &&
                    !(music.allowed ?? false))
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
