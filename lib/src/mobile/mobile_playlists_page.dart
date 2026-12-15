import "dart:async";

import "package:amped_library/amped_library.dart" show SavedPlaylist;
import "package:amped_logging/amped_logging.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:file_selector/file_selector.dart";
import "package:material_ui/material_ui.dart";

import "mobile_shell.dart";

/// The saved playlists: load one in place of the playlist, add it to it,
/// rename it or delete it, and import a playlist file.
class MobilePlaylistsPage extends StatelessWidget {
  const MobilePlaylistsPage({required this.shell, super.key});

  final MobileShell shell;

  Future<void> _import(BuildContext context) async {
    final text = shell.localizations;
    try {
      final file = await openFile(
        acceptedTypeGroups: const [anyPlaylistFile],
      );
      if (file == null) return;
      await shell.importPlaylist(file.path, file.name);
    } on Object catch (error) {
      Arcane.log(
        "Could not import the playlist",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "MobilePlaylistsPage",
      );
      shell.showMessage(text.mobileImportFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = shell.localizations;
    return Scaffold(
      appBar: AppBar(title: Text(text.mobilePlaylists)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => unawaited(_import(context)),
        icon: const Icon(Icons.file_open),
        label: Text(text.mobileImportPlaylist),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: shell.savedPlaylists,
          builder: (context, _) {
            final playlists = shell.savedPlaylists.playlists;
            if (playlists.isEmpty) {
              return Center(
                child: ContentWidth(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      text.mobileNoSavedPlaylists,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              );
            }
            return ContentWidthList(
              padding: const EdgeInsets.only(bottom: 88),
              builder: (padding) => ListView.builder(
                // Room for the last row above the button.
                padding: padding,
                itemCount: playlists.length,
                itemBuilder: (context, index) =>
                    _PlaylistRow(shell, playlists[index]),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A saved playlist, with the menu that adds, renames and deletes it.
class _PlaylistRow extends StatelessWidget {
  const _PlaylistRow(this.shell, this.playlist);

  final MobileShell shell;
  final SavedPlaylist playlist;

  @override
  Widget build(BuildContext context) {
    final text = shell.localizations;
    return ListTile(
      key: ValueKey(playlist.id),
      leading: const Icon(Icons.queue_music),
      title: Text(playlist.name),
      subtitle: Text(text.mobileTrackCount(playlist.items.length)),
      onTap: () => unawaited(shell.loadPlaylist(playlist)),
      trailing: PopupMenuButton<void Function()>(
        onSelected: (action) => action(),
        itemBuilder: (context) => [
          PopupMenuItem(
            value: () => unawaited(
              shell.addToPlaylist([
                for (final item in playlist.items) item.location,
              ]),
            ),
            child: Text(text.mobileAddToPlaylist),
          ),
          PopupMenuItem(
            value: () => unawaited(shell.renamePlaylist(playlist)),
            child: Text(text.mlRenamePlaylistTitle),
          ),
          PopupMenuItem(
            value: () {
              unawaited(shell.ratings.rate([playlist.ratingKey], 0));
              unawaited(shell.savedPlaylists.delete(playlist.id));
            },
            child: Text(text.delete),
          ),
        ],
      ),
    );
  }
}

/// Lets any file be picked as a playlist: the systems don't agree on what
/// type a playlist file is.
const anyPlaylistFile = XTypeGroup(
  label: "playlist",
  mimeTypes: ["*/*"],
  uniformTypeIdentifiers: ["public.item"],
);
