import "dart:async";

import "package:amped/src/common/radio_library_page.dart";
import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart"
    show sourceFailureOf;
import "package:amped_radio/amped_radio.dart";
import "package:amped_remote_sources/amped_remote_sources.dart"
    show RemoteSourcesApi;
import "package:amped_shared_ui/amped_shared_ui.dart" show SourceFailureText;
import "package:amped_skins/amped_skins.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart" show Icons;
import "package:window_dock/window_dock.dart";

import "amped_shell.dart";
import "bookmark_menu.dart";
import "disc_menus.dart";

/// The Media Library's contents, wired to the shell: the same in a classic
/// skin's library window and in a modern skin's `guid:ml` component, in the
/// active skin's list colours.
class LibraryContent extends StatelessWidget {
  const LibraryContent({
    required this.shell,
    this.classicFrame = false,
    super.key,
  });

  final AmpedShell shell;

  /// Whether the content sits in the base skin's own window frame (which a
  /// modern skin without a library window gets): then it has that skin's
  /// colors and scrollbars, not the modern skin's.
  final bool classicFrame;

  /// The list colours of the active skin: a classic skin's playlist editor
  /// colours, or a modern skin's `wasabi.list.*` (Wasabi 5's `pledit.*`
  /// names as a fallback).
  PlEditConfig _colors(ClassicSkinData base) =>
      colorsFor(shell, base, classicFrame: classicFrame);

  /// [_colors] for [shell]'s active skin, for what else wears its colors.
  static PlEditConfig colorsFor(
    AmpedShell shell,
    ClassicSkinData base, {
    bool classicFrame = false,
  }) {
    final modern = shell.skin.wasabi;
    if (modern == null || classicFrame) return base.pledit;
    Color pick(List<String> ids, Color fallback) {
      for (final id in ids) {
        if (modern.color(id) case final color?) return color;
      }
      return fallback;
    }

    // A selection color that is gray (or none) is replaced by the theme's
    // accent, in a lightness that the list text reads on.
    final vivid = modern.accentColor;
    final accent = vivid == null
        ? null
        : HSLColor.fromColor(vivid)
              .withLightness(
                HSLColor.fromColor(vivid).lightness.clamp(0.3, 0.5),
              )
              .toColor();
    final text = pick([
      "wasabi.list.text",
      "pledit.text",
      "studio.list.text",
    ], base.pledit.normal);
    final background = pick([
      "wasabi.list.background",
      "pledit.background",
      "studio.list.background",
      // A Wasabi 3 palette without a list background: the LCD's, which its
      // list text colour is made for.
      if (modern.color("studio.list.text") != null) "studio.textBar.background",
    ], base.pledit.normalBg);
    final chosen = pick([
      "wasabi.list.text.selected.background",
      "pledit.text.selected.background",
      "studio.list.item.selected",
    ], base.pledit.selectedBg);
    final accentChosen =
        accent != null && HSLColor.fromColor(chosen).saturation < 0.15
        ? accent
        : chosen;
    // The library paints this highlight text on the selection and on the
    // list background alike (checkmarks, tints, borders), so it must read
    // on both. It reads on the list background first, and then the
    // selection background gives way until the text reads on it too.
    final current = wasabiLegible(
      pick([
        "wasabi.list.text.selected",
        "studio.list.item.selected.fg",
        "wasabi.list.text.current",
        "pledit.text.current",
      ], base.pledit.current),
      background,
    );
    return base.pledit.copyWith(
      // A skin's own list colours can be too close to each other to read
      // in a list this size.
      normal: wasabiLegible(text, background),
      current: current,
      normalBg: background,
      selectedBg: wasabiLegibleSurface(current, accentChosen),
      // The skin's default list font (`arial`); the system Arial when the
      // skin defines none of its own.
      fontName: modern.fontFamily("arial"),
    );
  }

  /// Draws the library's buttons with the modern skin's own button pieces,
  /// when it has them.
  Widget Function(String, bool, VoidCallback)? _buttonBuilder() {
    final modern = shell.skin.wasabi;
    if (modern == null || classicFrame || !WasabiGridButton.supported(modern)) {
      return null;
    }
    return (label, enabled, onPressed) => WasabiGridButton(
      skin: modern,
      label: label,
      enabled: enabled,
      onPressed: onPressed,
      height: 22,
    );
  }

  /// Reads the source [id] anew.
  Future<void> _refresh(String id) async {
    final server = shell.sources.remoteOf(id);
    if (server == null) return;
    await shell.sources.reload(server.id);
  }

  Future<void> _checkEpisodes(String id, List<String> paths) async {
    final server = shell.sources.remoteOf(id);
    if (server == null) return;
    await shell.sources.checkForNewEpisodes(server.id, paths: paths);
  }

  /// Opens the form of the server the source [id] is of, where it is signed
  /// in again.
  void _editSource(String id) {
    if (shell.sources.serverOf(id) case final server?) {
      shell.editSource(server);
    }
  }

  List<NativeMenuItem> _stationItems(RadioStation station) =>
      stationBookmarkItems(
        shell.localizations,
        shell.bookmarkActions,
        station,
      );

  /// The radio: the directory to browse and the stations kept as favorites,
  /// both drawn by the library's station page.
  LibrarySourceSection _radioSection() {
    final text = lookupRadioLocalizations(
      Locale(shell.localizations.localeName.split("_").first),
    );
    void play(RadioStation station) =>
        unawaited(shell.files.playLocation(station.streamUrl));
    void add(RadioStation station) =>
        unawaited(shell.files.addLocation(station.streamUrl));
    return LibrarySourceSection(
      id: radioSectionId,
      kind: LibrarySourceKind.radio,
      sources: [
        LibrarySource(
          id: radioBrowseSourceId,
          label: text.radioBrowse,
          icon: Icons.travel_explore,
          page: (_) => RadioLibraryPage(
            bloc: shell.radio,
            favorites: false,
            text: text,
            onPlay: play,
            onAdd: add,
            stationItems: _stationItems,
          ),
        ),
        LibrarySource(
          id: radioFavoritesSourceId,
          label: text.radioFavorites,
          icon: Icons.favorite_border,
          page: (_) => RadioLibraryPage(
            bloc: shell.radio,
            favorites: true,
            text: text,
            onPlay: play,
            onAdd: add,
            stationItems: _stationItems,
          ),
        ),
      ],
    );
  }

  /// The menu of the tracks at [paths], picked in [panel] when it can hide
  /// its artwork.
  /// Adds [paths] to a playlist a server keeps, and says in the song title
  /// how that went.
  Future<void> _addToServerPlaylist(
    AmpedShell shell,
    String sourceId,
    String playlistId,
    List<String> paths,
  ) async {
    final l = shell.localizations;
    final name = shell.sources.playlistName(sourceId, playlistId);
    String said;
    try {
      final added = await shell.sources.addToPlaylist(
        sourceId,
        playlistId,
        paths,
      );
      said = added == 0
          ? l.serverPlaylistNothingAdded(name)
          : l.serverPlaylistAdded(added, name);
    } on Object catch (error) {
      Arcane.log(
        "Could not add to a playlist",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "LibraryContent",
      );
      said = l.serverPlaylistAddFailed(
        name,
        sourceFailureOf(error).describe(l),
      );
    }
    final title = shell.songTitleOverride;
    title.value = said;
    Timer(const Duration(seconds: 4), () {
      if (title.value == said) title.value = null;
    });
  }

  void _showTrackMenu(
    AmpedShell shell,
    List<String> paths, {
    required LibraryViewController controller,
    PanelArtwork? panel,
  }) {
    final discTracks = shell.audioCd?.selectionOf(paths);
    shell.showMenu([
      ...LibraryMenu.context(
        shell.libraryMenus,
        paths,
        panel: panel,
        showDetails: controller.showDetails,
      ),
      if (discTracks != null) ...[
        const NativeMenuItem.separator(),
        ...DiscMenus.tracks(shell, discTracks),
      ],
    ], null);
  }

  @override
  Widget build(BuildContext context) {
    final skin = shell.skins.current.classicData;
    // The library's presses are its own, in a modern skin's component as in a
    // classic window: they never drag the window or open its main menu.
    return SkinNoWindowDrag(
      child: ListenableBuilder(
        // A modern skin's color theme changes the colors it is drawn in.
        listenable: Listenable.merge([
          shell.sources,
          ?shell.audioCd,
          shell.libraryPreferencesChanged,
          ?shell.skin.wasabi?.colorThemes,
        ]),
        builder: (context, _) => OfflineCopies(
          notifier: shell.downloads,
          stateOf: offlineStateOf(shell.sources),
          onToggle: (location) =>
              unawaited(shell.sources.toggleDownload(location)),
          onRetry: (location) =>
              unawaited(shell.sources.retryDownload(location)),
          onRemove: (location) =>
              unawaited(shell.sources.removeDownload(location)),
          child: OfflineFolders(
            notifier: shell.watchFolders,
            child: TrackDragOutScope(
              dragOut: shell.trackDragOut,
              child: _WithController(
                builder: (controller) => LibraryView(
                  library: shell.library,
                  sections: [
                    ...shell.sources.sections(
                      localLabel: shell.localizations.mlSourceLocal,
                      allMoviesLabel: shell.localizations.mlSourceAllMovies,
                      allShowsLabel: shell.localizations.mlSourceAllShows,
                      allLabel: shell.localizations.mlSourceAll,
                      moviesLabel: shell.localizations.mlSourceMovies,
                      showsLabel: shell.localizations.mlSourceShows,
                      seasonLabel: shell.localizations.mlSeason,
                    ),
                    ?shell.audioCd?.section(onRip: shell.ripDisc),
                    _radioSection(),
                  ],
                  colors: _colors(skin),
                  buttonBuilder: _buttonBuilder(),
                  // A modern skin has no scrollbar bitmaps: the list draws its own.
                  skin: shell.skin is! ModernSkin || classicFrame ? skin : null,
                  // Menus the desktop shows natively, outside the window.
                  onShowChoices: (items) => shell.showMenu(items, null),
                  localizations: shell.localizations,
                  onRefresh: _refresh,
                  onCheckEpisodes: _checkEpisodes,
                  canRefresh: (id) => shell.sources.remoteOf(id) != null,
                  onFixSource: _editSource,
                  onRetrySource: shell.sources.retry,
                  onPlay: (paths) =>
                      unawaited(shell.files.openPaths(paths, play: true)),
                  onEnqueue: (paths) =>
                      unawaited(shell.files.openPaths(paths, play: false)),
                  onAddMedia: () =>
                      unawaited(shell.libraryActions.addToLibrary()),
                  onPlayAt: (path, at) =>
                      unawaited(shell.files.playAt(path, at)),
                  coverLoader: shell.covers.readCoverBytes,
                  onOpenArtwork: shell.requests.showArtwork,
                  settings: shell.libraryViewSettings,
                  onSettingsChanged: shell.saveLibraryViewSettings,
                  playlists: shell.savedPlaylists,
                  playStats: shell.playStats,
                  bookmarks: shell.bookmarks,
                  onOpenBookmarks: (ids, {required play}) =>
                      unawaited(shell.bookmarkActions.open(ids, play: play)),
                  onBookmarkMenu: (ids) => shell.showMenu(
                    LibraryMenu.bookmarkContext(shell.libraryMenus, ids),
                    null,
                  ),
                  onBookmarkFolderMenu: (id) => shell.showMenu(
                    LibraryMenu.bookmarkFolderContext(shell.libraryMenus, id),
                    null,
                  ),
                  onNewBookmarkFolder: (kind) =>
                      unawaited(shell.bookmarkActions.newBookmarkFolder(kind)),
                  ratings: shell.ratings,
                  onSavePlaylist: () => unawaited(
                    shell.libraryActions.saveCurrentPlaylistToLibrary(),
                  ),
                  onCopyPlaylist: (name, tracks) => unawaited(
                    shell.libraryActions.newSavedPlaylist(
                      suggested: name,
                      items: [
                        for (final track in tracks) SavedPlaylistItem.of(track),
                      ],
                    ),
                  ),
                  onNewPlaylist: () =>
                      unawaited(shell.libraryActions.newSavedPlaylist()),
                  onRemoveFromPlaylist: (id, indices) =>
                      unawaited(shell.savedPlaylists.removeAt(id, indices)),
                  onMoveInPlaylist: (id, indices, to) =>
                      unawaited(shell.savedPlaylists.move(id, indices, to)),
                  onDropOnPlaylist: (id, paths) => unawaited(
                    shell.libraryActions.addToSavedPlaylist(id, paths),
                  ),
                  onDropOnServerPlaylist: (sourceId, playlistId, paths) =>
                      unawaited(
                        _addToServerPlaylist(
                          shell,
                          sourceId,
                          playlistId,
                          paths,
                        ),
                      ),
                  onDropOnNewPlaylist: (paths) => unawaited(
                    shell.libraryActions.addToSavedPlaylist(null, paths),
                  ),
                  onImportPlaylists: () =>
                      unawaited(shell.libraryActions.importPlaylists()),
                  onSectionMenu: (kind) {
                    final items = LibraryMenu.sectionContext(
                      shell.libraryMenus,
                      kind,
                    );
                    if (items.isNotEmpty) shell.showMenu(items, null);
                  },
                  onPlaylistMenu: (id, [artwork]) => shell.showMenu(
                    LibraryMenu.savedPlaylistContext(
                      shell.libraryMenus,
                      id,
                      artwork: artwork,
                    ),
                    null,
                  ),
                  onPlaylistRowMenu: (id, paths, [artwork]) => shell.showMenu(
                    LibraryMenu.savedPlaylistContext(
                      shell.libraryMenus,
                      id,
                      tracks: paths,
                      artwork: artwork,
                    ),
                    null,
                  ),
                  trackWork: shell.audioCd?.trackWork,
                  searchTrailing: (context, source) {
                    final discs = shell.audioCd?.discs ?? const [];
                    if (discs.isEmpty) return null;
                    // The disc that is picked in the tree, else the first.
                    final target =
                        shell.audioCd?.discOf(source?.id ?? "") ?? discs.first;
                    return RipButton(
                      settings: shell.ripSettings,
                      onRip: (options) =>
                          shell.ripDisc(target, options: options),
                    );
                  },
                  onSourceMenu: (source) {
                    final disc = shell.audioCd?.discOf(source.id);
                    shell.showMenu(
                      disc != null
                          ? DiscMenus.disc(shell, disc)
                          : source.bookmarks != null
                          ? LibraryMenu.bookmarkRowContext(
                              shell.libraryMenus,
                              source.bookmarks!,
                            )
                          : LibraryMenu.sourceContext(
                              shell.libraryMenus,
                              source.id,
                            ),
                      null,
                    );
                  },
                  controller: controller,
                  onContextMenu: (paths) =>
                      _showTrackMenu(shell, paths, controller: controller),
                  onPanelMenu: (paths, artwork) => _showTrackMenu(
                    shell,
                    paths,
                    panel: artwork,
                    controller: controller,
                  ),
                  onPanelArtwork: shell.libraryMenus.setPanelArtwork,
                  podcasts: PodcastDiscovery(
                    search: RemoteSourcesApi(shell.sources).searchPodcasts,
                    details: (podcast) => RemoteSourcesApi(
                      shell.sources,
                    ).podcastDetails(podcast.feed),
                    onSubscribe: (podcast) =>
                        shell.requests.showAddPodcast(initial: podcast),
                    onAdd: shell.requests.showAddPodcast,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Keeps a [LibraryViewController] for as long as the library's view is shown.
class _WithController extends StatefulWidget {
  const _WithController({required this.builder});

  final Widget Function(LibraryViewController controller) builder;

  @override
  State<_WithController> createState() => _WithControllerState();
}

class _WithControllerState extends State<_WithController> {
  final LibraryViewController _controller = LibraryViewController();

  @override
  Widget build(BuildContext context) => widget.builder(_controller);
}
