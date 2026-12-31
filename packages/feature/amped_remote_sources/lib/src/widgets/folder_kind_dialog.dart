import "package:amped_library/amped_library.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

import "../generated/remote_sources_localizations.dart";

/// The kinds a phone or tablet offers.
const handheldFolderKinds = [
  FolderKind.mixed,
  FolderKind.music,
  FolderKind.movies,
  FolderKind.shows,
  FolderKind.videos,
  FolderKind.audiobooks,
  FolderKind.podcasts,
];

/// What a folder of [kind] is said to hold.
String folderKindName(RemoteSourcesLocalizations l10n, FolderKind kind) =>
    switch (kind) {
      FolderKind.mixed => l10n.libraryFolderKindMixed,
      FolderKind.music => l10n.libraryFolderKindMusic,
      FolderKind.movies => l10n.libraryFolderKindMovies,
      FolderKind.shows => l10n.libraryFolderKindShows,
      FolderKind.videos => l10n.libraryFolderKindVideos,
      FolderKind.audiobooks => l10n.libraryFolderKindAudiobooks,
      FolderKind.podcasts => l10n.libraryFolderKindPodcasts,
    };

IconData folderKindIcon(FolderKind kind) => switch (kind) {
  FolderKind.mixed => Icons.folder,
  FolderKind.music => Icons.library_music_outlined,
  FolderKind.movies => Icons.movie_outlined,
  FolderKind.shows => Icons.tv,
  FolderKind.videos => Icons.video_library_outlined,
  FolderKind.audiobooks => Icons.menu_book_outlined,
  FolderKind.podcasts => Icons.podcasts,
};

/// Asks what a folder holds, offering [kinds]; [selected] is ticked. Null
/// when the dialog was dismissed.
Future<FolderKind?> pickFolderKind(
  BuildContext context, {
  List<FolderKind> kinds = FolderKind.values,
  FolderKind? selected,
}) => showPlatformDialog<FolderKind>(
  context: context,
  // The dialog is a route of its own, so it brings its own strings.
  builder: (context) => Localizations.override(
    context: context,
    delegates: const [RemoteSourcesLocalizations.delegate],
    child: Builder(
      builder: (context) {
        final l10n = RemoteSourcesLocalizations.of(context);
        return PlatformDialog(
          title: Text(l10n.libraryFolderKindTitle),
          children: [
            for (final kind in kinds)
              PlatformListTile(
                key: ValueKey("folder-kind-${kind.name}"),
                leading: PlatformGlyph(folderKindIcon(kind)),
                title: Text(folderKindName(l10n, kind)),
                trailing: kind == selected
                    ? const PlatformGlyph(Icons.check)
                    : null,
                selected: kind == selected,
                onTap: () => Navigator.of(context).pop(kind),
              ),
          ],
        );
      },
    ),
  ),
);
