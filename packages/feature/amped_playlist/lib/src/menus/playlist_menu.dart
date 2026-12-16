import "dart:async";
import "dart:ui" show Locale;

import "package:amped_l10n/amped_l10n.dart";
import "package:flutter/foundation.dart" show VoidCallback;
import "package:window_dock/window_dock.dart";

import "../classes/playlist.dart";
import "../generated/playlist_localizations.dart";

/// The menus of the playlist window's buttons: Remove, Select, Misc, Sort and
/// File Info.
abstract final class PlaylistMenu {
  /// The playlist REM button's menu (right-click).
  static List<NativeMenuItem> remove(
    Playlist playlist,
    AppLocalizations localizations,
  ) {
    final l10n = lookupPlaylistLocalizations(
      Locale(localizations.localeName.split("_").first),
    );
    return [
      NativeMenuItem(
        label: localizations.removeSelected,
        shortcut: "Delete",
        onSelected: playlist.removeSelected,
      ),
      NativeMenuItem(
        label: l10n.cropSelected,
        shortcut: "Ctrl+Delete",
        onSelected: playlist.crop,
      ),
      NativeMenuItem(
        label: localizations.clearPlaylist,
        shortcut: "Ctrl+Shift+Delete",
        onSelected: playlist.clear,
      ),
      NativeMenuItem(
        label: localizations.remove,
        children: removeMisc(playlist, localizations),
      ),
    ];
  }

  /// The REM button's "Remove..." menu (its top option, and a submenu of
  /// [playlistRemove]).
  static List<NativeMenuItem> removeMisc(
    Playlist playlist,
    AppLocalizations localizations,
  ) {
    final l10n = lookupPlaylistLocalizations(
      Locale(localizations.localeName.split("_").first),
    );
    return [
      NativeMenuItem(
        label: l10n.removeMissingFiles,
        shortcut: "Alt+Delete",
        onSelected: playlist.removeDeadFiles,
      ),
      NativeMenuItem(label: l10n.physicallyRemoveFiles),
    ];
  }

  /// The playlist SEL button's menu (right-click).
  static List<NativeMenuItem> select(
    Playlist playlist,
    AppLocalizations localizations,
  ) => [
    NativeMenuItem(
      label: localizations.selectAll,
      shortcut: "Ctrl+A",
      onSelected: playlist.selectAll,
    ),
    NativeMenuItem(
      label: localizations.selectNone,
      onSelected: playlist.selectNone,
    ),
    NativeMenuItem(
      label: localizations.invertSelection,
      shortcut: "Ctrl+I",
      onSelected: playlist.invertSelection,
    ),
  ];

  /// The playlist MISC button's menu (right-click).
  static List<NativeMenuItem> misc(
    Playlist playlist,
    AppLocalizations localizations, {
    VoidCallback? onFileInfo,
    VoidCallback? onRebuildTitles,
  }) => [
    NativeMenuItem(
      label: localizations.fileInfo,
      children: fileInfo(localizations, onFileInfo: onFileInfo),
    ),
    NativeMenuItem(
      label: localizations.sort,
      children: sort(playlist, localizations),
    ),
    NativeMenuItem(
      label: localizations.misc,
      children: miscOptions(
        playlist,
        localizations,
        onRebuildTitles: onRebuildTitles,
      ),
    ),
  ];

  /// The playlist MISC button's "Sort" menu.
  static List<NativeMenuItem> sort(
    Playlist playlist,
    AppLocalizations localizations,
  ) => [
    NativeMenuItem(
      label: localizations.sortByTitle,
      shortcut: "Ctrl+Shift+1",
      onSelected: () => unawaited(playlist.sort(PlaylistSort.title)),
    ),
    NativeMenuItem(
      label: localizations.sortByFilename,
      shortcut: "Ctrl+Shift+2",
      onSelected: () => unawaited(playlist.sort(PlaylistSort.fileName)),
    ),
    NativeMenuItem(
      label: localizations.sortByPath,
      shortcut: "Ctrl+Shift+3",
      onSelected: () => unawaited(playlist.sort(PlaylistSort.path)),
    ),
    NativeMenuItem(
      label: localizations.sortByArtist,
      onSelected: () => unawaited(playlist.sort(PlaylistSort.artist)),
    ),
    NativeMenuItem(
      label: localizations.sortByAlbum,
      onSelected: () => unawaited(playlist.sort(PlaylistSort.album)),
    ),
    NativeMenuItem(
      label: localizations.sortByArtistAlbum,
      onSelected: () => unawaited(playlist.sort(PlaylistSort.artistAlbum)),
    ),
    const NativeMenuItem.separator(),
    NativeMenuItem(
      label: localizations.reverseList,
      shortcut: "Ctrl+R",
      onSelected: playlist.reverse,
    ),
    NativeMenuItem(
      label: localizations.randomizeList,
      shortcut: "Ctrl+Shift+R",
      onSelected: playlist.randomize,
    ),
  ];

  /// The playlist MISC button's "File info" menu.
  static List<NativeMenuItem> fileInfo(
    AppLocalizations localizations, {
    VoidCallback? onFileInfo,
  }) {
    final l10n = lookupPlaylistLocalizations(
      Locale(localizations.localeName.split("_").first),
    );
    return [
      NativeMenuItem(
        label: localizations.fileInfoEllipsis,
        shortcut: "Alt+3",
        onSelected: onFileInfo,
      ),
      NativeMenuItem(
        label: l10n.playlistEntryEllipsis,
        shortcut: "Ctrl+E",
      ),
    ];
  }

  /// The playlist MISC button's "Misc" menu. [onRebuildTitles] takes the
  /// place of rebuilding the selected entries' titles.
  static List<NativeMenuItem> miscOptions(
    Playlist playlist,
    AppLocalizations localizations, {
    VoidCallback? onRebuildTitles,
  }) {
    final l10n = lookupPlaylistLocalizations(
      Locale(localizations.localeName.split("_").first),
    );
    return [
      NativeMenuItem(
        label: l10n.generateHtmlPlaylist,
        shortcut: "Ctrl+Alt+G",
      ),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: localizations.rebuildTitles,
        shortcut: "Ctrl+Alt+E",
        onSelected:
            onRebuildTitles ??
            () => unawaited(playlist.rebuildSelectedTitles()),
      ),
    ];
  }
}
