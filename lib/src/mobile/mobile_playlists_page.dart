import "dart:async";

import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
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
    return PlatformScaffold(
      appBar: PlatformAppBar(title: Text(text.mobilePlaylists)),
      floatingActionButton: PlatformFloatingButton(
        onPressed: () => unawaited(_import(context)),
        icon: Icons.file_open,
        label: text.mobileImportPlaylist,
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([shell.savedPlaylists, shell.sources]),
          builder: (context, _) {
            final playlists = shell.savedPlaylists.playlists;
            final served = [
              for (final section in shell.sources.sections(
                localLabel: text.mlSourceLocal,
              ))
                if (section.id == playlistsSectionId) ...section.sources,
            ];
            if (playlists.isEmpty && served.isEmpty) {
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
                itemCount: playlists.length + served.length,
                itemBuilder: (context, index) => index < playlists.length
                    ? _PlaylistRow(shell, playlists[index])
                    : _ServerPlaylistRow(
                        shell,
                        served[index - playlists.length],
                      ),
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
    return PlatformListTile(
      key: ValueKey(playlist.id),
      leading: const PlatformGlyph(Icons.queue_music),
      title: Text(playlist.name),
      subtitle: Text(text.mobileTrackCount(playlist.items.length)),
      onTap: () => unawaited(shell.loadPlaylist(playlist)),
      trailing: PlatformPopupMenuButton<void Function()>(
        onSelected: (action) => action(),
        itemBuilder: (context) => [
          PlatformPopupMenuItem(
            value: () => unawaited(
              shell.addToPlaylist([
                for (final item in playlist.items) item.location,
              ]),
            ),
            child: Text(text.mobileAddToPlaylist),
          ),
          PlatformPopupMenuItem(
            value: () => unawaited(shell.renamePlaylist(playlist)),
            child: Text(text.mlRenamePlaylistTitle),
          ),
          PlatformPopupMenuItem(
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

/// A server's playlist: load it, add it to the playlist or keep a copy.
class _ServerPlaylistRow extends StatelessWidget {
  const _ServerPlaylistRow(this.shell, this.source);

  final MobileShell shell;
  final LibrarySource source;

  /// Runs [use] with the playlist's tracks, or says why there are none.
  Future<void> _withTracks(
    Future<void> Function(List<SavedPlaylistItem> items) use,
  ) async {
    final tracks = await source.serverPlaylist!.read?.call();
    if (tracks == null) {
      shell.showMessage(shell.localizations.mobilePlaylistUnread);
      return;
    }
    await use([for (final track in tracks) SavedPlaylistItem.of(track)]);
  }

  @override
  Widget build(BuildContext context) {
    final text = shell.localizations;
    final name = source.serverPlaylist!.name;
    return PlatformListTile(
      key: ValueKey(source.id),
      leading: SourceTypeLogo(
        source.type!,
        width: 20,
        textColor: IconTheme.of(context).color!,
        iconColor: IconTheme.of(context).color!,
      ),
      title: Text(source.label),
      onTap: () => unawaited(
        _withTracks(
          (items) => shell.loadPlaylist(SavedPlaylist(0, name, items)),
        ),
      ),
      trailing: PlatformPopupMenuButton<void Function()>(
        onSelected: (action) => action(),
        itemBuilder: (context) => [
          PlatformPopupMenuItem(
            value: () => unawaited(
              _withTracks(
                (items) => shell.addToPlaylist([
                  for (final item in items) item.location,
                ]),
              ),
            ),
            child: Text(text.mobileAddToPlaylist),
          ),
          PlatformPopupMenuItem(
            value: () => unawaited(
              _withTracks((items) => shell.copyPlaylist(name, items)),
            ),
            child: Text(text.mobileSaveCopy),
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
