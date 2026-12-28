import "dart:async";
import "dart:math";

import "package:amped_classic_skin/amped_classic_skin.dart" show ClassicMenu;
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_skin/amped_skin.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

import "../app/bookmark_actions.dart";
import "../app/bookmark_menu.dart";
import "../player/player_state.dart";
import "mobile_file_picker.dart";
import "mobile_saved_playlists.dart";
import "mobile_window_state.dart";

/// What the classic player's menus hold on a phone: the items of each menu,
/// and the icons of the main and sort menus. Showing them (as sheets) is the
/// shell's, which has the screen.
class MobileMenus {
  MobileMenus({
    required this.player,
    required this.localizations,
    required this.windowState,
    required this._airPlay,
    required this._offersCast,
    required this._showCast,
    required this._showAirPlay,
    required this.picking,
    required this.saving,
    required this.bookmarkActions,
    required this._editBookmarks,
    required this._ratingItems,
    required this._radioItems,
    required this._generateItems,
    required this._showMessage,
    required this._showSkins,
    required this._showPreferences,
    required this._showAbout,
    required this._showFileInfo,
    required this._showItemInfo,
    required this._replayGuide,
    required this._offersCoffee,
    required this._showCoffee,
  });

  final PlayerState player;
  final AppLocalizations localizations;
  final MobileWindowState windowState;
  final MobileFilePicker picking;
  final MobileSavedPlaylists saving;
  final BookmarkActions bookmarkActions;

  /// Whether the phone plays elsewhere through AirPlay too, as an iPhone
  /// does.
  final bool _airPlay;

  /// Whether the main menu offers Cast: a cast is on, or could start.
  final bool Function() _offersCast;

  /// Shows the cast devices.
  final VoidCallback _showCast;

  /// Shows the system's list of AirPlay outputs.
  final VoidCallback _showAirPlay;

  /// Shows the bookmarks in the Media Library, to edit them.
  final VoidCallback _editBookmarks;

  /// The "Rate" choices for the items at some locations.
  final List<NativeMenuItem> Function(List<String> locations) _ratingItems;

  /// The "Generate playlist" entry for some playlist entries.
  final List<NativeMenuItem> Function(List<PlaylistEntry> entries)
  _generateItems;

  /// What keeps the radio streams among some playlist entries as favorites,
  /// or lets them go.
  final List<NativeMenuItem> Function(Iterable<PlaylistEntry> entries)
  _radioItems;
  final void Function(String message) _showMessage;
  final VoidCallback _showSkins;
  final VoidCallback _showPreferences;
  final VoidCallback _showAbout;

  /// Shows the file info of the picked tracks.
  final Future<void> Function() _showFileInfo;

  /// Shows what is known of the items at some locations.
  final Future<void> Function(List<String> locations) _showItemInfo;

  /// Shows the first-run feature guide again.
  final VoidCallback _replayGuide;

  /// Whether the main menu offers Buy Me a Coffee.
  final bool Function() _offersCoffee;

  /// Opens the Buy Me a Coffee page.
  final VoidCallback _showCoffee;

  /// What [menu] holds on a phone.
  List<NativeMenuItem> items(ClassicMenu menu) {
    final playlist = player.playlist;
    final text = localizations;
    return switch (menu) {
      ClassicMenu.main || ClassicMenu.options => mainMenu(),
      ClassicMenu.visualization || ClassicMenu.eqPresets => const [],
      ClassicMenu.playlistContext => trackMenu(),
      ClassicMenu.playlistAdd => [
        NativeMenuItem(
          label: text.addFiles,
          onSelected: () => unawaited(picking.addFiles()),
        ),
        NativeMenuItem(
          label: text.mobileAddVideos,
          onSelected: () => unawaited(picking.addVideos()),
        ),
        NativeMenuItem(
          label: text.addFolder,
          onSelected: () => unawaited(picking.addFolder()),
        ),
        NativeMenuItem(
          label: text.addUrl,
          onSelected: () => unawaited(picking.addUrl()),
        ),
      ],
      ClassicMenu.playlistRemove => PlaylistMenu.remove(playlist, text),
      ClassicMenu.playlistRemoveMisc => PlaylistMenu.removeMisc(
        playlist,
        text,
      ),
      ClassicMenu.playlistSelect => PlaylistMenu.select(playlist, text),
      // File info has nothing to choose from on a phone: it opens at once.
      ClassicMenu.playlistMisc => [
        for (final item in PlaylistMenu.misc(
          playlist,
          text,
          onFileInfo: () => unawaited(_showFileInfo()),
          onRebuildTitles: rebuildTitles,
        ))
          item.label == text.fileInfo
              ? NativeMenuItem(
                  label: text.fileInfoEllipsis,
                  onSelected: () => unawaited(_showFileInfo()),
                )
              : item,
      ],
      ClassicMenu.playlistFileInfo => PlaylistMenu.fileInfo(
        text,
        onFileInfo: () => unawaited(_showFileInfo()),
      ),
      ClassicMenu.playlistSort => PlaylistMenu.sort(playlist, text),
      ClassicMenu.playlistMiscOptions => PlaylistMenu.miscOptions(
        playlist,
        text,
        onRebuildTitles: rebuildTitles,
      ),
      ClassicMenu.playlistList => [
        NativeMenuItem(label: text.newPlaylist, onSelected: playlist.clear),
        NativeMenuItem(
          label: text.savePlaylist,
          onSelected: () => unawaited(saving.saveList()),
        ),
        NativeMenuItem(
          label: text.openPlaylist,
          onSelected: () => saving.showPlaylists(),
        ),
      ],
    };
  }

  /// The main menu. Adding to the playlist, and saving and opening one, are
  /// in the playlist window's own menus and the Media Library.
  List<NativeMenuItem> mainMenu() {
    final text = localizations;
    return [
      NativeMenuItem(
        label: text.equalizer,
        checked: player.eqOpen,
        onSelected: () => windowState.toggle(SkinWindow.eq),
      ),
      NativeMenuItem(
        label: text.playlistEditor,
        checked: player.plOpen,
        onSelected: () => windowState.toggle(SkinWindow.pl),
      ),
      NativeMenuItem(
        label: text.video,
        checked: player.videoOpen,
        onSelected: () => windowState.toggle(SkinWindow.video),
      ),
      NativeMenuItem(
        label: text.albumArt,
        checked: player.albumArtOpen,
        onSelected: () => windowState.toggle(SkinWindow.albumArt),
      ),
      NativeMenuItem(
        label: text.visualizerTitle,
        checked: windowState.visOpen,
        onSelected: () => windowState.toggle(SkinWindow.vis),
      ),
      NativeMenuItem(
        label: text.mediaLibrary,
        checked: windowState.libraryOpen,
        onSelected: () => windowState.toggle(SkinWindow.library),
      ),
      bookmarksMenuItem(text, bookmarkActions, onEdit: _editBookmarks),
      if (_airPlay)
        NativeMenuItem(label: text.mobileAirPlay, onSelected: _showAirPlay),
      if (_offersCast())
        NativeMenuItem(label: text.mobileCast, onSelected: _showCast),
      const NativeMenuItem.separator(),
      NativeMenuItem(label: text.skins, onSelected: _showSkins),
      NativeMenuItem(label: text.preferences, onSelected: _showPreferences),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: text.mobileShowFeatureGuide,
        onSelected: _replayGuide,
      ),
      NativeMenuItem(label: text.aboutAmpedTitle, onSelected: _showAbout),
      if (_offersCoffee())
        NativeMenuItem(label: text.buyMeACoffee, onSelected: _showCoffee),
    ];
  }

  List<NativeMenuItem> trackMenu() {
    final playlist = player.playlist;
    final selected = playlist.selected;
    final any = selected.isNotEmpty;
    return [
      NativeMenuItem(
        label: localizations.playItems,
        onSelected: any
            ? () => unawaited(player.playIndex(selected.reduce(min)))
            : null,
      ),
      ..._generateItems([
        for (final index in selected.toList()..sort()) playlist.entries[index],
      ]),
      NativeMenuItem(
        label: localizations.removeItems,
        onSelected: any ? playlist.removeSelected : null,
      ),
      NativeMenuItem(
        label: localizations.cropFiles,
        onSelected: any ? playlist.crop : null,
      ),
      NativeMenuItem(
        label: localizations.viewItemInfo(selected.length),
        onSelected: any
            ? () => unawaited(
                _showItemInfo([
                  for (final index in selected.toList()..sort())
                    playlist.entries[index].location,
                ]),
              )
            : null,
      ),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: localizations.bookmarkItems,
        onSelected: any
            ? () => unawaited(bookmarkActions.addSelectedOrCurrent())
            : null,
      ),
      ...itemBookmarkItems(localizations, bookmarkActions, [
        for (final index in selected) playlist.entries[index].location,
      ]),
      NativeMenuItem(label: localizations.rateItems, children: _rate()),
      ..._radioItems([for (final index in selected) playlist.entries[index]]),
    ];
  }

  /// The "Rate" choices for the playlist's selected items.
  List<NativeMenuItem> _rate() {
    final playlist = player.playlist;
    return _ratingItems([
      for (final index in playlist.selected) playlist.entries[index].location,
    ]);
  }

  /// Reads anew the titles of the picked tracks, or of all with none picked:
  /// a finger rarely has some picked, and the entry must do something.
  void rebuildTitles() {
    final playlist = player.playlist;
    if (playlist.isEmpty) {
      _showMessage(localizations.mobilePlaylistEmpty);
    } else if (playlist.selected.isEmpty) {
      unawaited(
        playlist.rebuildTitles({
          for (var i = 0; i < playlist.length; i++) i,
        }),
      );
    } else {
      unawaited(playlist.rebuildSelectedTitles());
    }
  }

  /// The main menu's icons, by label.
  Map<String, IconData> get mainIcons => {
    localizations.equalizer: Icons.equalizer,
    localizations.playlistEditor: Icons.queue_music,
    localizations.video: Icons.movie,
    localizations.albumArt: Icons.album,
    localizations.visualizerTitle: Icons.graphic_eq,
    localizations.mediaLibrary: Icons.library_music,
    localizations.bookmarks: Icons.bookmarks_outlined,
    localizations.bookmarkAddCurrent: Icons.bookmark_add_outlined,
    localizations.bookmarkPosition: Icons.more_time,
    localizations.bookmarkEdit: Icons.edit_outlined,
    localizations.bookmarkImport: Icons.file_download_outlined,
    localizations.bookmarkExport: Icons.file_upload_outlined,
    localizations.bookmarkItems: Icons.bookmark_add_outlined,
    localizations.mobileCast: Icons.cast,
    localizations.mobileAirPlay: Icons.airplay,
    localizations.skins: Icons.palette,
    localizations.preferences: Icons.settings,
    localizations.aboutAmpedTitle: Icons.info_outline,
    localizations.mobileShowFeatureGuide: Icons.tour_outlined,
  };

  /// The sort list's icons, by label.
  Map<String, IconData> get sortIcons => {
    localizations.sortByTitle: Icons.title,
    localizations.sortByFilename: Icons.description,
    localizations.sortByPath: Icons.folder,
    localizations.sortByArtist: Icons.person,
    localizations.sortByAlbum: Icons.album,
    localizations.sortByArtistAlbum: Icons.recent_actors,
    localizations.reverseList: Icons.swap_vert,
    localizations.randomizeList: Icons.shuffle,
  };
}
