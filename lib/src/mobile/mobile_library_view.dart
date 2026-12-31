import "dart:async";

import "package:amped/src/common/radio_library_page.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_podcast/amped_podcast.dart" show PodcastSearchResult;
import "package:amped_radio/amped_radio.dart";
import "package:amped_remote_sources/amped_remote_sources.dart"
    show AddPodcastFlow, RemoteSourcesApi, folderKindIcon, removeConfirmation;
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_skin/amped_skin.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

import "../app/bookmark_menu.dart";
import "../dialogs/dialog_theme.dart";
import "../dialogs/unsubscribe_page.dart";
import "device_music.dart";
import "mobile_library_frame.dart";
import "mobile_library_menus.dart";
import "mobile_shell.dart";
import "mobile_sources_page.dart";
import "video_folders.dart";

/// The id of the tree's section of the music on the phone itself.
const deviceSectionId = "device";

/// What the id of a watched folder's videos source starts with: the videos
/// prefix, then the folder's, so it is told apart from the folder's music
/// source and from the folders iOS lends.
const videoFolderSourcePrefix = "$videoSourcePrefix$folderSourcePrefix";

/// The sections of a phone's Media Library: the music on the phone (the
/// Music library on iOS, the added folders on Android), the videos (the
/// folders the user picked, and the videos of the servers, which the manager
/// lists once they have some), and the remote sources. The library view adds
/// the playlists and statistics. With [onAddSource], each section of servers
/// ends in a row that calls it, and the "Remote" one is there even with
/// none. [onAddFolder] does the same for the folders of an Android phone;
/// iOS has no folders in its library.
List<LibrarySourceSection> mobileSections(
  MobileShell shell, {
  VoidCallback? onAddSource,
  Future<bool> Function()? onAddFolder,
}) {
  final music = shell.music;
  final device = <LibrarySource>[
    if (music is MusicAppLibrary && (music.allowed ?? false))
      LibrarySource(
        id: musicSourceId,
        label: shell.localizations.mobileOnThisDevice,
        library: music.library,
        icon: Icons.smartphone,
        emptyMessage: music.reading
            ? shell.localizations.mlTrackCount(0)
            : shell.localizations.mobileMusicLibraryEmpty,
        onOpen: () => unawaited(music.load()),
      ),
    if (music is FolderMusic)
      for (final folder in music.folders)
        // Books and episodes are listed in their own sections.
        if (music.watched.kindFor(folder).isMusic)
          LibrarySource(
            id: "$folderSourcePrefix$folder",
            label: folderName(folder),
            library: music.libraryOf(folder),
            icon: Icons.folder,
            hasMenu: true,
            emptyMessage: shell.localizations.mobileNoMusicInFolder,
          ),
  ];
  final denied = music is MusicAppLibrary && music.allowed == false;
  final addFolder = music is FolderMusic ? onAddFolder : null;
  final text = shell.localizations;
  // The manager's tree, read once: the sources of its Videos section sit
  // with the phone's folders of videos, its other sections below.
  final managed = shell.sources.sections(
    localLabel: text.mlSourceLocal,
    allLabel: text.mlSourceAll,
    allMoviesLabel: text.mlSourceAllMovies,
    allShowsLabel: text.mlSourceAllShows,
    moviesLabel: text.mlSourceMovies,
    showsLabel: text.mlSourceShows,
  );
  return [
    if (device.isNotEmpty || denied || addFolder != null)
      LibrarySourceSection(
        id: deviceSectionId,
        kind: LibrarySourceKind.local,
        sources: device,
        actions: [
          // Where the Music library would be: the way to let Amped read it.
          if (denied)
            LibrarySectionAction(
              shell.localizations.mobileAllowMusic,
              () => unawaited(shell.bridge.openSettings()),
              icon: Icons.lock_open,
              inPane: true,
            ),
          if (addFolder != null)
            LibrarySectionAction(
              shell.localizations.mobileAddFolderRow,
              addFolder,
              icon: Icons.add,
            )
          // The same button, in the same place, as the other tabs have.
          else if (onAddSource != null)
            LibrarySectionAction(
              shell.localizations.mobileAddSourceRow,
              onAddSource,
              icon: Icons.add,
            ),
        ],
      ),
    ?_videoSection(shell, managed),
    ..._serverSections(shell, managed, onAddSource),
    _radioSection(shell),
  ];
}

/// The videos of the phone — the folders Android watches, listed as their
/// kind says, and the ones iOS lends through the system's picker — and the
/// videos of the servers, which [managed] (the manager's tree) lists once a
/// server has some to show. Null when there is none to list and no way to add
/// one.
LibrarySourceSection? _videoSection(
  MobileShell shell,
  List<LibrarySourceSection> managed,
) {
  final music = shell.music;
  final folders = music is FolderMusic ? music : null;
  // iOS keeps the system's folder picker; Android adds a folder of videos
  // through the kind dialog, which offers the video kinds.
  final canAdd = music is! FolderMusic;
  final sources = <LibrarySource>[
    if (folders != null)
      for (final folder in folders.folders)
        if (folders.watched.kindFor(folder).takesVideo)
          _watchedVideoSource(shell, folders, folder),
    for (final folder in shell.videoFolders.folders)
      LibrarySource(
        id: "$videoSourcePrefix${folder.id}",
        label: folder.name,
        library: folder.library,
        icon: Icons.folder,
        hasMenu: true,
        plainVideos: true,
        emptyMessage: folder.reachable
            ? shell.localizations.mobileNoVideosInFolder
            : shell.localizations.mobileVideoFolderUnreachable,
      ),
    for (final section in managed)
      if (section.id == videosSectionId) ...section.sources,
  ];
  if (sources.isEmpty && !canAdd) return null;
  return LibrarySourceSection(
    id: videosSectionId,
    kind: LibrarySourceKind.videos,
    sources: sources,
    actions: [
      if (canAdd)
        LibrarySectionAction(
          shell.localizations.mobileAddVideoFolderRow,
          () => unawaited(shell.videoFolders.add()),
          icon: Icons.add,
        ),
    ],
  );
}

/// The source of the videos of watched [folder], in the videos section: its
/// own id, so it is told apart from the folder's music source.
LibrarySource _watchedVideoSource(
  MobileShell shell,
  FolderMusic music,
  String folder,
) {
  final kind = music.watched.kindFor(folder);
  return LibrarySource(
    id: "$videoFolderSourcePrefix$folder",
    label: folderName(folder),
    library: music.videoLibraryOf(folder),
    icon: folderKindIcon(kind),
    hasMenu: true,
    movies: kind == FolderKind.movies,
    shows: kind == FolderKind.shows,
    plainVideos: kind != FolderKind.movies && kind != FolderKind.shows,
    emptyMessage: shell.localizations.mobileNoVideosInFolder,
  );
}

/// The radio: one page that lists the directory, with the stations kept as
/// favorites pinned above its genres.
LibrarySourceSection _radioSection(MobileShell shell) {
  List<NativeMenuItem> stationItems(RadioStation station) =>
      stationBookmarkItems(shell.localizations, shell.bookmarkActions, station);
  final text = lookupRadioLocalizations(
    Locale(shell.localizations.localeName.split("_").first),
  );
  void play(RadioStation station) =>
      unawaited(shell.playTracks([station.streamUrl]));
  void add(RadioStation station) =>
      unawaited(shell.addToPlaylist([station.streamUrl]));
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
          pinFavorites: true,
          text: text,
          onPlay: play,
          onAdd: add,
          stationItems: stationItems,
        ),
      ),
    ],
  );
}

List<LibrarySourceSection> _serverSections(
  MobileShell shell,
  List<LibrarySourceSection> managed,
  VoidCallback? onAddSource,
) {
  // The phone has no Local group here, so the "All" music source leads the
  // remote sources.
  final allMusic = [
    for (final section in managed)
      for (final source in section.sources)
        if (source.id == LibrarySourceManager.allMusicSourceId) source,
  ];
  final servers = [
    for (final section in managed)
      if (section.kind == LibrarySourceKind.remote)
        LibrarySourceSection(
          id: section.id,
          kind: section.kind,
          label: section.label,
          actions: section.actions,
          sources: [...allMusic, ...section.sources],
        )
      else if (section.kind == LibrarySourceKind.playlists ||
          section.kind == LibrarySourceKind.podcasts ||
          section.kind == LibrarySourceKind.audiobooks)
        section,
  ];
  if (onAddSource == null) return servers;
  final add = LibrarySectionAction(
    shell.localizations.mobileAddSourceRow,
    onAddSource,
    icon: Icons.add,
  );
  return [
    // Where the first server is added from.
    if (!servers.any((s) => s.kind == LibrarySourceKind.remote))
      LibrarySourceSection(
        id: remoteSectionId,
        kind: LibrarySourceKind.remote,
        sources: const [],
        actions: [add],
      ),
    for (final section in servers)
      // Playlists are no sources to add.
      if (section.kind == LibrarySourceKind.playlists)
        section
      else
        LibrarySourceSection(
          id: section.id,
          kind: section.kind,
          label: section.label,
          sources: section.sources,
          actions: [...section.actions, add],
        ),
  ];
}

/// The sources of [mobileSections].
List<LibrarySource> mobileSources(MobileShell shell) => [
  for (final section in mobileSections(shell)) ...section.sources,
];

/// What a folder's source is called: the folder's own name.
String folderName(String folder) => folder
    .split("/")
    .lastWhere((part) => part.isNotEmpty, orElse: () => folder);

/// How a phone's library starts, before anything was changed: the title
/// first, where a narrow screen shows it, and the details folded away.
const phoneLibrarySettings = LibraryViewSettings(
  musicColumns: [
    LibraryColumn.title,
    LibraryColumn.artist,
    LibraryColumn.length,
    LibraryColumn.rating,
    LibraryColumn.album,
    LibraryColumn.number,
    LibraryColumn.genre,
  ],
  columns: [
    LibraryColumn.title,
    LibraryColumn.published,
    LibraryColumn.length,
    LibraryColumn.progress,
    LibraryColumn.rating,
    LibraryColumn.number,
    LibraryColumn.album,
  ],
  // Episodes and parts are listed, with the picture of their podcast or book.
  podcastLayout: MusicLayout.tracks,
  bookLayout: MusicLayout.tracks,
  coverCollapsed: true,
);

/// The Media Library of a phone or tablet: the desktop's, for touch, in the
/// skin's library window frame and colors. It fills the box it is given,
/// wherever that is (it needs no page of its own, only a MaterialApp with the
/// shell's navigator and messenger above it). The sections are tabs above it,
/// with the sources of the open one below them, in a box of any size: a
/// tablet has the phone's layout too.
class MobileLibraryView extends StatefulWidget {
  const MobileLibraryView({required this.shell, this.onClose, super.key});

  final MobileShell shell;

  /// What the frame's close button does; without it, it closes the shell's
  /// library window.
  final VoidCallback? onClose;

  @override
  State<MobileLibraryView> createState() => _MobileLibraryViewState();
}

class _MobileLibraryViewState extends State<MobileLibraryView> {
  MobileShell get shell => widget.shell;

  /// The settings the view starts with, when none were saved.
  LibraryViewSettings? _settings;

  /// The search, kept here so that it outlives the view inside, which a
  /// change of the window's size may build anew.
  final TextEditingController _search = TextEditingController();

  final LibraryViewController _controller = LibraryViewController();

  late final MobileLibraryActions _actions = MobileLibraryActions(
    shell,
    tagsOf: _tagsOf,
    unsubscribe: (subscription) => _confirmRemove(
      removeConfirmation(shell.localizations, shell.sources, subscription),
      () => shell.sources.remove(subscription.id),
    ),
    unsubscribeServer: _unsubscribeServer,
  );

  @override
  void initState() {
    super.initState();
    if (!shell.libraryViewSettingsRead) {
      unawaited(
        shell.readLibraryViewSettings().then((_) {
          if (mounted) setState(() {});
        }),
      );
    }
    // The Music library is part of the Media Library without being added:
    // the system asks whether it may be, the first time.
    if (shell.music case final MusicAppLibrary music) unawaited(music.load());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  TrackTags? _tagsOf(String location) {
    for (final source in mobileSources(shell)) {
      if (source.library?.tagsOf(location) case final tags?) return tags;
    }
    return null;
  }

  /// A menu drawn as the main menu is, headed by [title] (what it is of).
  void _menu(List<NativeMenuItem> items, {Widget? header}) {
    unawaited(
      shell.showItems(items, icons: _actions.menuIcons, header: header),
    );
  }

  /// [_tagsOf], or what a server says of an item that is not in a library.
  TrackTags? _knownTags(String location) =>
      _tagsOf(location) ?? shell.sources.itemOf(location);

  /// The picture of the track at [path]: the one its source names, else the
  /// one read for the track itself.
  Future<ImageProvider?> _picture(String path, TrackTags? tags) async {
    if (tags?.imageUrl ?? tags?.showImageUrl case final url?) {
      return networkImage(url);
    }
    final bytes = await shell.readCover(path);
    return bytes == null ? null : MemoryImage(bytes);
  }

  /// The heading of the menu of the tracks at [paths] when they are one album:
  /// its cover, with the album and its artist. Null for other tracks.
  (String, Set<String>)? _albumOf(List<String> paths) {
    if (paths.length < 2) return null;
    final tags = [for (final path in paths) _tagsOf(path)];
    final first = tags.first;
    final album = first?.album;
    if (first == null ||
        album == null ||
        album.trim().isEmpty ||
        tags.any((t) => t?.album != album)) {
      return null;
    }
    final artists = {
      for (final t in tags)
        if (t?.artist case final artist? when artist.isNotEmpty) artist,
    };
    return (album, artists);
  }

  PlEditConfig get _colors => shell.skin?.pledit ?? const PlEditConfig();

  void _close() {
    final close = widget.onClose;
    if (close != null) return close();
    shell.setOpen(SkinWindow.library, false);
  }

  /// What the Material parts (the ways to add a source, the music's access)
  /// wear of the skin.
  ThemeData _theme(ThemeData base, PlEditConfig colors) {
    final font = colors.fontName.isEmpty ? "Arial" : colors.fontName;
    return base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primary: colors.current,
        onPrimary: colors.selectedBg,
        surface: colors.normalBg,
        onSurface: colors.normal,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: colors.normal,
        displayColor: colors.normal,
        fontFamily: font,
      ),
      iconTheme: base.iconTheme.copyWith(color: colors.normal),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.selectedBg,
          foregroundColor: colors.current,
          shape: const RoundedRectangleBorder(),
        ),
      ),
    );
  }

  void _manage() => shell.showMediaSources(context);

  void _addSource() => shell.showAddSource(context);

  void _openSources(MobileSourcesPage page) =>
      unawaited(shell.pushPage((_) => page));

  /// The menu of [source] (a long press): exporting a row of
  /// bookmarks; removing a folder; refreshing, editing and removing the server
  /// a source is of.
  void _sourceMenu(LibrarySource source) {
    if (source.bookmarks case final kind?) {
      _menu(
        LibraryMenu.bookmarkRowContext(shell.bookmarkActions, kind),
        header: MenuHeading.icon(title: source.label, icon: Icons.bookmarks),
      );
      return;
    }
    final text = shell.localizations;
    final music = shell.music;
    // A watched folder — its music, or its videos — is removed as a whole.
    if (music is FolderMusic) {
      for (final prefix in [videoFolderSourcePrefix, folderSourcePrefix]) {
        if (!source.id.startsWith(prefix)) continue;
        final folder = source.id.substring(prefix.length);
        _menu([
          NativeMenuItem(
            label: text.libraryRemoveSource,
            onSelected: () => unawaited(
              _confirmRemove(
                text.mobileRemoveFolderConfirm(source.label),
                () => music.remove(folder),
              ),
            ),
          ),
        ], header: MenuHeading.icon(title: source.label, icon: Icons.folder));
        return;
      }
    }
    if (_videoFolder(source.id) case final folder?) {
      _menu([
        NativeMenuItem(
          label: text.mlMenuRefreshSource,
          onSelected: () => unawaited(shell.videoFolders.rescan()),
        ),
        NativeMenuItem(
          label: text.libraryRemoveSource,
          onSelected: () => unawaited(
            _confirmRemove(
              text.mobileRemoveFolderConfirm(folder.name),
              () => shell.videoFolders.remove(folder.id),
            ),
          ),
        ),
      ], header: MenuHeading.icon(title: folder.name, icon: Icons.folder));
      return;
    }
    // A server's audiobooks and its movies and shows are sources of their
    // own, of the server they belong to.
    final server = shell.sources.serverOf(source.id);
    if (server == null) return;
    _menu(
      [
        NativeMenuItem(
          label: text.mlMenuRefreshSource,
          onSelected: () => unawaited(_refresh(source.id)),
        ),
        NativeMenuItem(
          label: text.libraryEditSource,
          onSelected: () =>
              _openSources(MobileSourcesPage(shell: shell, editing: server)),
        ),
        NativeMenuItem(
          label: text.libraryRemoveSource,
          onSelected: () => unawaited(
            _confirmRemove(
              removeConfirmation(text, shell.sources, server),
              () => shell.sources.remove(server.id),
            ),
          ),
        ),
      ],
      header: _SourceHeader(
        source: source,
        server: server,
        text: shell.localizations,
      ),
    );
  }

  /// The video folder the source [id] lists, or null.
  VideoFolder? _videoFolder(String id) => shell.videoFolders.folders
      .where((folder) => "$videoSourcePrefix${folder.id}" == id)
      .firstOrNull;

  /// Opens the dialog that searches for podcasts and subscribes to them, or
  /// that subscribes to [initial], a podcast the library's search found.
  void _addPodcast([PodcastSearchResult? initial]) => unawaited(
    showPlatformDialog<void>(
      context: shell.dialogContext(context),
      builder: (dialog) => PlatformDialog(
        child: SizedBox(
          width: 480,
          height: 520,
          child: AddPodcastFlow(
            sources: shell.sources,
            initial: initial,
            onClose: () => Navigator.of(dialog).pop(),
          ),
        ),
      ),
    ),
  );

  /// Asks [question], and calls [remove] once it is confirmed.
  Future<void> _unsubscribeServer(ServerPodcast podcast) =>
      showPlatformDialog<void>(
        context: shell.dialogContext(context),
        builder: (dialog) => PlatformDialog(
          child: SizedBox(
            width: 440,
            height: 360,
            child: UnsubscribePage(
              sources: shell.sources,
              podcast: podcast,
              onClose: () => Navigator.of(dialog).pop(),
            ),
          ),
        ),
      );

  Future<void> _confirmRemove(
    String question,
    Future<void> Function() remove,
  ) async {
    final text = shell.localizations;
    final confirmed = await showPlatformDialog<bool>(
      context: shell.dialogContext(context),
      builder: (context) => PlatformDialog(
        content: Text(question),
        actions: [
          PlatformTextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(text.cancel),
          ),
          PlatformFilledButton(
            key: const ValueKey("source-remove-confirm"),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(text.libraryRemoveSource),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await remove();
  }

  /// Reads the source [id] anew: the phone's music, or from its server.
  Future<void> _refresh(String id) async {
    final isBooks = id.startsWith(bookSourcePrefix);
    final server = isBooks ? id.substring(bookSourcePrefix.length) : id;
    if (_videoFolder(id) != null) {
      await shell.videoFolders.rescan();
    } else if (id == musicSourceId ||
        id.startsWith(folderSourcePrefix) ||
        id.startsWith(videoFolderSourcePrefix)) {
      final music = shell.music;
      if (music is MusicAppLibrary && !(music.allowed ?? false)) {
        await music.load();
      } else {
        await music?.rescan();
      }
    } else if (shell.sources.needsLogin(id)) {
      _editSource(server);
    } else if (isBooks) {
      await shell.sources.reload(server);
      await shell.sources.openBooks(server);
    } else if (id.startsWith(videoSourcePrefix)) {
      // A server's movies or shows: the server is read anew, as the menu of
      // the source does on the desktop.
      if (shell.sources.serverOf(id) case final videoServer?) {
        await shell.sources.reload(videoServer.id);
      }
    } else {
      await shell.sources.reload(id);
    }
  }

  /// Reads the podcasts of [id] anew, its server asked for new episodes.
  Future<void> _checkEpisodes(String id, List<String> paths) =>
      shell.sources.needsLogin(id)
      ? _refresh(id)
      : shell.sources.checkForNewEpisodes(id, paths: paths);

  /// Opens the form of the server the source [id] is of, where it is signed
  /// in again, as on the desktop. Also for the movies and shows of a server,
  /// which are of the server itself.
  void _editSource(String id) {
    if (shell.sources.serverOf(id) case final server?) {
      _openSources(MobileSourcesPage(shell: shell, editing: server));
    }
  }

  void _showArtwork(String title, ImageProvider image) => unawaited(
    showPlatformDialog<void>(
      context: shell.dialogContext(context),
      builder: (context) => GestureDetector(
        onTap: () => Navigator.of(context).pop(),
        child: InteractiveViewer(
          child: Image(image: image, semanticLabel: title),
        ),
      ),
    ),
  );

  Future<void> _playAt(String path, Duration at) async {
    await shell.playTracks([path]);
    shell.player.seekTo(at);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    // A change of skin changes the frame and the colors; a change of the
    // library's settings, from the Preferences page, changes what it lists.
    listenable: Listenable.merge([
      shell.skins,
      shell.sources,
      shell.savedPlaylists,
      shell.bookmarks,
      shell.player.playlist,
      shell.libraryPreferencesChanged,
      ?shell.music,
      shell.videoFolders,
    ]),
    builder: (context, _) {
      final colors = _colors;
      final skin = shell.skin;
      final Widget content = PlatformTheme(
        // Over a dark theme of the skin's, whatever the app's is.
        data: _theme(
          dialogTheme(background: colors.normalBg, accent: colors.selectedBg),
          colors,
        ),
        child: PlatformMaterial(
          color: colors.normalBg,
          textStyle: TextStyle(
            color: colors.normal,
            fontFamily: colors.fontName.isEmpty ? "Arial" : colors.fontName,
          ),
          child: !shell.libraryViewSettingsRead
              ? const SizedBox.expand()
              : LayoutBuilder(
                  builder: (context, box) {
                    final text = shell.localizations;
                    final settings = _settings ??=
                        shell.libraryViewSettings ?? phoneLibrarySettings;
                    final sections = mobileSections(
                      shell,
                      onAddSource: _addSource,
                      onAddFolder: shell.addMediaFolder,
                    );
                    final music = shell.music;
                    final denied =
                        music is MusicAppLibrary && music.allowed == false;
                    // One line: the library may have little height.
                    final allow = PlatformInkWell(
                      onTap: () => unawaited(shell.bridge.openSettings()),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        child: Row(
                          children: [
                            const PlatformGlyph(Icons.lock_open, size: 16),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                text.mobileAllowMusic,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const PlatformGlyph(Icons.chevron_right, size: 16),
                          ],
                        ),
                      ),
                    );
                    // The radio is always there, so it is no sign of a source.
                    if (sections.every(
                          (section) =>
                              section.sources.isEmpty ||
                              section.kind == LibrarySourceKind.radio,
                        ) &&
                        shell.savedPlaylists.playlists.isEmpty &&
                        shell.bookmarks.all.isEmpty) {
                      return Column(
                        children: [
                          if (denied) allow,
                          Expanded(
                            child: Center(
                              child: PlatformFilledButton.icon(
                                onPressed: _manage,
                                icon: const PlatformGlyph(Icons.add),
                                label: Text(text.mobileAddMediaSource),
                              ),
                            ),
                          ),
                        ],
                      );
                    }
                    final view = LibraryView(
                      searchController: _search,
                      touch: true,
                      sourcesOnTop: true,
                      // Where a phone has no local library of its own, the view
                      // never shows this one: it lists the sources of [sections].
                      library: shell.sources.local,
                      sections: sections,
                      colors: colors,
                      skin: shell.skin,
                      localizations: text,
                      settings: shell.libraryViewSettings ?? settings,
                      onSettingsChanged: shell.saveLibraryViewSettings,
                      coverLoader: shell.readCover,
                      onOpenArtwork: _showArtwork,
                      onPlayAt: (path, at) => unawaited(_playAt(path, at)),
                      onPlay: (paths) => unawaited(shell.playTracks(paths)),
                      onEnqueue: (paths) =>
                          unawaited(shell.addToPlaylist(paths)),
                      onSourceMenu: _sourceMenu,
                      onContextMenu: (paths) => _menu(
                        _actions.trackMenu(
                          paths,
                          showDetails: _controller.showDetails,
                        ),
                        header: _TracksHeading(
                          paths: paths,
                          album: _albumOf(paths),
                          tagsOf: _knownTags,
                          picture: _picture,
                        ),
                      ),
                      podcasts: PodcastDiscovery(
                        details: (podcast) =>
                            RemoteSourcesApi(shell.sources)
                                .podcastDetails(podcast.feed),
                        search: RemoteSourcesApi(shell.sources).searchPodcasts,
                        onSubscribe: (podcast) => _addPodcast(podcast),
                        onAdd: _addPodcast,
                      ),
                      onShowChoices: _menu,
                      onShowHeadedChoices: (header, items) =>
                          _menu(items, header: header),
                      onRefresh: _refresh,
                      onCheckEpisodes: _checkEpisodes,
                      onFixSource: _editSource,
                      onRetrySource: shell.sources.retry,
                      playlists: shell.savedPlaylists,
                      playStats: shell.playStats,
                      bookmarks: shell.bookmarks,
                      onOpenBookmarks: (ids, {required play}) => unawaited(
                        shell.bookmarkActions.open(ids, play: play),
                      ),
                      onBookmarkMenu: (ids) => _menu(
                        LibraryMenu.bookmarkContext(shell.bookmarkActions, ids),
                        header: switch (ids.length == 1
                            ? shell.bookmarks.byId(ids.single)
                            : null) {
                          final bookmark? => MenuHeading(
                            title: bookmark.title,
                            fallback: Icons.bookmark,
                            picture: _picture(
                              bookmark.location,
                              _tagsOf(bookmark.location),
                            ),
                            lines: [
                              bookmark.artist ?? "",
                              if (bookmark.position ?? bookmark.duration
                                  case final time?)
                                formatDuration(time),
                            ],
                          ),
                          null => null,
                        },
                      ),
                      onBookmarkFolderMenu: (id) => _menu(
                        LibraryMenu.bookmarkFolderContext(
                          shell.bookmarkActions,
                          id,
                        ),
                        header: MenuHeading.icon(
                          title: shell.bookmarks.folderById(id)?.name ?? "",
                          icon: Icons.folder,
                        ),
                      ),
                      onNewBookmarkFolder: (kind) => unawaited(
                        shell.bookmarkActions.newBookmarkFolder(kind),
                      ),
                      ratings: shell.ratings,
                      onSavePlaylist: () => unawaited(shell.saveList()),
                      onCopyPlaylist: (name, tracks) => unawaited(
                        shell.copyPlaylist(name, [
                          for (final track in tracks)
                            SavedPlaylistItem.of(track),
                        ]),
                      ),
                      canSavePlaylist: !shell.player.playlist.isEmpty,
                      onNewPlaylist: () => unawaited(_actions.newPlaylist()),
                      // Named in the list itself, not in a dialog.
                      onCreatePlaylist: (name) async {
                        await shell.savedPlaylists.create(name, const []);
                      },
                      onAddToPlaylist: (id) => unawaited(shell.addQueueTo(id)),
                      onAddPathsToPlaylist: (id, paths) => unawaited(
                        shell.savedPlaylists.appendItems(
                          id,
                          _actions.itemsOf(paths),
                        ),
                      ),
                      onImportPlaylists: () =>
                          unawaited(_actions.importPlaylist()),
                      onRemoveFromPlaylist: (id, indices) =>
                          unawaited(shell.savedPlaylists.removeAt(id, indices)),
                      onMoveInPlaylist: (id, indices, to) =>
                          unawaited(shell.savedPlaylists.move(id, indices, to)),
                      controller: _controller,
                      onRenamePlaylist: (id, name) =>
                          shell.savedPlaylists.rename(id, name),
                      onPlaylistMenu: (id, [_]) => _menu(
                        _actions.playlistMenu(
                          id,
                          rename: _controller.renamePlaylist,
                        ),
                        header: _PlaylistHeading(
                          shell.savedPlaylists.byId(id),
                          text: shell.localizations,
                        ),
                      ),
                      onPlaylistTrackMenu: (id, indices, paths) => _menu(
                        _actions.playlistTrackMenu(id, indices, paths),
                        header: _TracksHeading(
                          paths: paths,
                          known: indices.length == 1
                              ? shell.savedPlaylists
                                    .byId(id)
                                    ?.items
                                    .elementAtOrNull(indices.first)
                              : null,
                          tagsOf: _knownTags,
                          picture: _picture,
                        ),
                      ),
                    );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (music is MusicAppLibrary && music.reading)
                          const PlatformProgressBar(minHeight: 2),
                        Expanded(
                          // Android's folders say which of them can't be reached now.
                          child: OfflineCopies(
                            notifier: Listenable.merge([
                              shell.sources,
                              ?shell.sources.downloads,
                            ]),
                            stateOf: offlineStateOf(shell.sources),
                            onToggle: (location) => unawaited(
                              shell.sources.toggleDownload(location),
                            ),
                            onRetry: (location) => unawaited(
                              shell.sources.retryDownload(location),
                            ),
                            onRemove: (location) => unawaited(
                              shell.sources.removeDownload(location),
                            ),
                            child: music is FolderMusic
                                ? OfflineFolders(
                                    notifier: music.watched,
                                    child: view,
                                  )
                                : view,
                          ),
                        ),
                      ],
                    );
                  },
                ),
        ),
      );
      if (skin == null || skin.image("gen.bmp") == null) return content;
      return MobileLibraryFrame(
        skin: skin,
        title: shell.localizations.ampedLibraryWindow,
        closeLabel: shell.localizations.mlTouchClose,
        onClose: _close,
        child: content,
      );
    },
  );
}

/// How long [durations] are together; nothing when one is not known.
String _length(List<Duration?> durations) {
  if (durations.isEmpty || durations.contains(null)) return "";
  return formatDuration(
    durations.nonNulls.fold(Duration.zero, (sum, d) => sum + d),
  );
}

/// The heading of the menu of the tracks at [paths]: of one, its picture,
/// title and what is known of it; of an [album], its cover, name and artists;
/// else how many there are.
class _TracksHeading extends StatelessWidget {
  const _TracksHeading({
    required this.paths,
    required this.tagsOf,
    required this.picture,
    this.album,
    this.known,
  });

  final List<String> paths;
  final (String, Set<String>)? album;

  /// What a saved playlist recorded of the track, for one no source has tags
  /// of.
  final SavedPlaylistItem? known;
  final TrackTags? Function(String path) tagsOf;
  final Future<ImageProvider?> Function(String path, TrackTags? tags) picture;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    if (album case (final name, final artists)) {
      return MenuHeading(
        title: name,
        fallback: Icons.album,
        picture: picture(paths.first, tagsOf(paths.first)),
        lines: [artists.join(", ")],
      );
    }
    final tags = [for (final path in paths) tagsOf(path)];
    if (paths.length != 1) {
      return MenuHeading.icon(
        title: text.mlSelectedTrackCount(paths.length),
        icon: Icons.library_music,
        lines: [
          _length([for (final track in tags) track?.duration]),
        ],
      );
    }
    final path = paths.single;
    final track = tags.single;
    var title = track?.title?.trim() ?? "";
    var artist = track?.artist;
    if (title.isEmpty) {
      // A playlist records "Artist - Title".
      final recorded = known?.title ?? "";
      final split = recorded.indexOf(" - ");
      if (split > 0) artist = recorded.substring(0, split);
      title = split > 0 ? recorded.substring(split + 3) : recorded;
    }
    if (title.isEmpty) {
      final name = path.split(RegExp(r"[\\/]")).last;
      final dot = name.lastIndexOf(".");
      title = dot > 0 ? name.substring(0, dot) : name;
    }
    final published = track?.published;
    return MenuHeading(
      title: title,
      fallback: published == null ? Icons.music_note : Icons.podcasts,
      picture: picture(path, track),
      lines: [
        {artist, track?.album}.nonNulls.where((s) => s.isNotEmpty).join(" · "),
        [
          if (published != null)
            MaterialLocalizations.of(context)
                .formatMediumDate(published.toLocal()),
          if (track?.duration ?? known?.duration case final length?)
            formatDuration(length),
        ].join(" · "),
      ],
    );
  }
}

/// The heading of a saved playlist's menu: its name, how many tracks it has
/// and how long they play.
class _PlaylistHeading extends StatelessWidget {
  const _PlaylistHeading(this.playlist, {required this.text});

  final SavedPlaylist? playlist;
  final AppLocalizations text;

  @override
  Widget build(BuildContext context) {
    final items = playlist?.items ?? const <SavedPlaylistItem>[];
    return MenuHeading.icon(
      title: playlist?.name ?? "",
      icon: Icons.queue_music,
      lines: [
        [
          text.mlSelectedTrackCount(items.length),
          _length([for (final item in items) item.duration]),
        ].where((s) => s.isNotEmpty).join(" · "),
      ],
    );
  }
}

/// The heading of a server source's menu: its logo and name, the kind of
/// server, where it is and who it is signed in as, and why it failed when it
/// has.
class _SourceHeader extends StatelessWidget {
  const _SourceHeader({
    required this.source,
    required this.server,
    required this.text,
  });

  final LibrarySource source;
  final RemoteSourceConfig server;
  final AppLocalizations text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lines = [
      server.type.title(text),
      // A source with no name of its own is called by its address.
      if (server.server != server.name) server.server,
      // A token stands where the user name would.
      if (server.user.isNotEmpty &&
          server.user != LibrarySourceManager.plexUser)
        server.user,
    ];
    final error = source.error?.describe(text);
    // The logo and the name stand in the columns of the menu's icons and
    // entries, as the View sheet's own name does.
    final muted = TextStyle(color: scheme.onSurfaceVariant, fontSize: 12);
    return Row(
      spacing: 16,
      children: [
        SizedBox(
          width: 24,
          child: Center(
            child: SourceTypeLogo(
              server.type,
              width: 24,
              textColor: scheme.onSurface,
              iconColor: scheme.primary,
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  server.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
              Text(
                lines.join(" · "),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: muted,
              ),
              if (error != null)
                Text(
                  error,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: muted.copyWith(color: scheme.error),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
